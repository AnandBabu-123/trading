import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_cubit.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_state.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/trade/models/trade_order.dart';

void main() {
  group('Money exact integer-paise arithmetic', () {
    test('avoids floating-point drift on decimal prices and sums', () {
      final unitPrice = Money.fromRupees(19.99); // 1999 paise
      expect(unitPrice, 1999);

      final orderValue = Money.multiply(3, unitPrice); // 5997 paise = ₹59.97
      expect(orderValue, 5997);
      expect(Money.formatPaise(orderValue), '₹59.97');

      final delta = Money.fromRupees(0.1) + Money.fromRupees(0.2);
      expect(delta, 30); // Exact ₹0.30 (no 0.30000000000000004)
      expect(Money.formatSignedPaise(delta), '+₹0.30');
    });

    test('remainingCostAfterSell reduces proportionally and zeroes cleanly', () {
      final afterPartial = Money.remainingCostAfterSell(
        totalInvestedPaise: 100000,
        oldQuantity: 10,
        soldQuantity: 4,
      );
      expect(afterPartial, 60000);

      final afterFull = Money.remainingCostAfterSell(
        totalInvestedPaise: 100000,
        oldQuantity: 10,
        soldQuantity: 10,
      );
      expect(afterFull, 0);
    });
  });

  group('PortfolioCubit execution, holdings, sorting & persistence', () {
    late LocalStorageService storage;
    late MarketFeedService feed;
    late PortfolioCubit cubit;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = await LocalStorageService.create();
      feed = MarketFeedService(autoStart: false);
      cubit = PortfolioCubit(storage: storage, feed: feed);
    });

    tearDown(() async {
      await cubit.close();
      feed.dispose();
    });

    test('buy updates wallet + weighted avg cost; sell to zero removes holding', () {
      // Price 1: ₹100.00 (10000 paise)
      feed.emitSingleTickForSymbol('ITC', 10000);
      final buy1 = cubit.placeMarketOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        quantity: 10,
      );
      expect(buy1.isSuccess, isTrue);
      expect(
        cubit.state.walletBalancePaise,
        StocksCatalog.initialWalletBalancePaise - 100000,
      );

      // Price 2 rises to ₹130.00 (13000 paise), buy 10 more -> avg = ₹115.00
      feed.emitSingleTickForSymbol('ITC', 13000);
      final buy2 = cubit.placeMarketOrder(
        symbol: 'ITC',
        side: OrderSide.buy,
        quantity: 10,
      );
      expect(buy2.isSuccess, isTrue);

      final holdingAfterBuys = cubit.state.holdingFor('ITC')!;
      expect(holdingAfterBuys.quantity, 20);
      expect(holdingAfterBuys.totalInvestedPaise, 230000);
      expect(holdingAfterBuys.avgCostPaise, 11500);

      // Excess sell rejected
      final badSell = cubit.placeMarketOrder(
        symbol: 'ITC',
        side: OrderSide.sell,
        quantity: 21,
      );
      expect(badSell.isSuccess, isFalse);

      // Partial sell keeps remaining holding & credits wallet
      final sellPart = cubit.placeMarketOrder(
        symbol: 'ITC',
        side: OrderSide.sell,
        quantity: 5,
      );
      expect(sellPart.isSuccess, isTrue);
      expect(cubit.state.holdingFor('ITC')!.quantity, 15);

      // Full sell removes holding completely
      final sellRest = cubit.placeMarketOrder(
        symbol: 'ITC',
        side: OrderSide.sell,
        quantity: 15,
      );
      expect(sellRest.isSuccess, isTrue);
      expect(cubit.state.holdingFor('ITC'), isNull);
      expect(cubit.state.holdings, isEmpty);
      expect(cubit.state.orders.length, 4);
    });

    test('blocks buy exceeding wallet balance', () {
      feed.emitSingleTickForSymbol('TCS', 400000); // ₹4,000/share
      final res = cubit.placeMarketOrder(
        symbol: 'TCS',
        side: OrderSide.buy,
        quantity: 200, // ₹8,00,000 > ₹5,00,000 balance
      );
      expect(res.isSuccess, isFalse);
      expect(res.errorMessage, contains('Insufficient balance'));
      expect(cubit.state.holdings, isEmpty);
    });

    test('live sorting reorders by P&L descending when stock moves from loss to gain', () {
      feed.emitSingleTickForSymbol('SBIN', 10000);
      feed.emitSingleTickForSymbol('INFY', 10000);
      cubit.placeMarketOrder(symbol: 'SBIN', side: OrderSide.buy, quantity: 10);
      cubit.placeMarketOrder(symbol: 'INFY', side: OrderSide.buy, quantity: 10);

      // INFY up (+₹200), SBIN down (-₹100) -> INFY leads P&L desc
      feed.emitSingleTickForSymbol('INFY', 12000);
      feed.emitSingleTickForSymbol('SBIN', 9000);
      var sorted = cubit.sortedHoldings(cubit.state.holdings);
      expect(sorted.map((h) => h.symbol).toList(), ['INFY', 'SBIN']);

      // SBIN surges (+₹500), overtakes INFY
      feed.emitSingleTickForSymbol('SBIN', 15000);
      sorted = cubit.sortedHoldings(cubit.state.holdings);
      expect(sorted.map((h) => h.symbol).toList(), ['SBIN', 'INFY']);

      // Symbol ascending check
      cubit.setSort(HoldingsSortField.symbol);
      sorted = cubit.sortedHoldings(cubit.state.holdings);
      expect(sorted.map((h) => h.symbol).toList(), ['INFY', 'SBIN']);
    });

    test('persists wallet, holdings, and orders across simulated restart', () async {
      feed.emitSingleTickForSymbol('RELIANCE', 300000);
      cubit.placeMarketOrder(
        symbol: 'RELIANCE',
        side: OrderSide.buy,
        quantity: 3,
      );

      final expectedWallet = cubit.state.walletBalancePaise;
      await cubit.close();

      // New storage + cubit simulating fresh app launch
      final freshStorage = await LocalStorageService.create();
      final freshCubit = PortfolioCubit(storage: freshStorage, feed: feed);

      expect(freshCubit.state.walletBalancePaise, expectedWallet);
      expect(freshCubit.state.holdingFor('RELIANCE')?.quantity, 3);
      expect(freshCubit.state.orders.length, 1);
      await freshCubit.close();
    });
  });
}
