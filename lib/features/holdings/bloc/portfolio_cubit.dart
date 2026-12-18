import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_state.dart';
import 'package:trading_app/features/holdings/models/holding_model.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/trade/models/trade_order.dart';

/// Result returned from [PortfolioCubit.placeMarketOrder].
class OrderExecutionResult {
  final bool isSuccess;
  final TradeOrder? order;
  final String? errorMessage;

  const OrderExecutionResult._({
    required this.isSuccess,
    this.order,
    this.errorMessage,
  });

  factory OrderExecutionResult.success(TradeOrder order) =>
      OrderExecutionResult._(isSuccess: true, order: order);

  factory OrderExecutionResult.failure(String message) =>
      OrderExecutionResult._(isSuccess: false, errorMessage: message);
}

/// Manages wallet balance, simulated order execution at live LTP, holdings,
/// order history, and local persistence across app restarts.
class PortfolioCubit extends Cubit<PortfolioState> {
  final LocalStorageService _storage;
  final MarketFeedService _feed;

  PortfolioCubit({
    required LocalStorageService storage,
    required MarketFeedService feed,
  })  : _storage = storage,
        _feed = feed,
        super(
          const PortfolioState(
            walletBalancePaise: StocksCatalog.initialWalletBalancePaise,
            holdings: [],
            orders: [],
          ),
        ) {
    _hydrate();
  }

  void _hydrate() {
    final savedWallet = _storage.loadWalletBalancePaise();
    final savedHoldings = _storage.loadHoldings();
    final savedOrders = _storage.loadOrders();

    final validSymbols = StocksCatalog.bySymbol;
    final holdings = (savedHoldings ?? const [])
        .map(HoldingModel.fromJson)
        .where((h) => h.quantity > 0 && validSymbols.containsKey(h.symbol))
        .toList();

    final orders = (savedOrders ?? const [])
        .map(TradeOrder.fromJson)
        .where((o) => validSymbols.containsKey(o.symbol) && o.quantity > 0)
        .toList();

    emit(
      PortfolioState(
        walletBalancePaise:
            savedWallet ?? StocksCatalog.initialWalletBalancePaise,
        holdings: holdings,
        orders: orders,
      ),
    );
  }

  /// Change holdings sorting field; tapping the active field toggles asc/desc.
  void setSort(HoldingsSortField field) {
    if (state.sortField == field) {
      emit(state.copyWith(sortAscending: !state.sortAscending));
    } else {
      final defaultAsc = field == HoldingsSortField.symbol;
      emit(state.copyWith(sortField: field, sortAscending: defaultAsc));
    }
  }

  /// Execute a simulated market Buy or Sell order using live LTP at submit time.
  OrderExecutionResult placeMarketOrder({
    required String symbol,
    required OrderSide side,
    required int quantity,
  }) {
    if (!StocksCatalog.bySymbol.containsKey(symbol)) {
      return OrderExecutionResult.failure('Invalid stock symbol: $symbol');
    }
    if (quantity <= 0) {
      return OrderExecutionResult.failure(
        'Quantity must be a positive whole number.',
      );
    }

    final liveQuote = _feed.currentQuote(symbol);
    final int executionPricePaise = liveQuote.ltpPaise;
    final int orderValuePaise = Money.multiply(quantity, executionPricePaise);
    final HoldingModel? existing = state.holdingFor(symbol);

    late int nextWallet;
    late List<HoldingModel> nextHoldings;

    if (side == OrderSide.buy) {
      if (orderValuePaise > state.walletBalancePaise) {
        return OrderExecutionResult.failure(
          'Insufficient balance: order requires ${Money.formatPaise(orderValuePaise)}, available ${Money.formatPaise(state.walletBalancePaise)}.',
        );
      }

      nextWallet = state.walletBalancePaise - orderValuePaise;
      final updatedHolding = existing == null
          ? HoldingModel(
              symbol: symbol,
              quantity: quantity,
              totalInvestedPaise: orderValuePaise,
            )
          : HoldingModel(
              symbol: symbol,
              quantity: existing.quantity + quantity,
              totalInvestedPaise: existing.totalInvestedPaise + orderValuePaise,
            );

      nextHoldings = [
        ...state.holdings.where((h) => h.symbol != symbol),
        updatedHolding,
      ];
    } else {
      final int heldQty = existing?.quantity ?? 0;
      if (heldQty == 0) {
        return OrderExecutionResult.failure(
          'You do not hold any shares of $symbol to sell.',
        );
      }
      if (quantity > heldQty) {
        return OrderExecutionResult.failure(
          'Insufficient quantity: tried to sell $quantity, but you hold $heldQty.',
        );
      }

      nextWallet = state.walletBalancePaise + orderValuePaise;
      final int remainingQty = heldQty - quantity;

      if (remainingQty == 0) {
        nextHoldings =
            state.holdings.where((h) => h.symbol != symbol).toList();
      } else {
        final int remainingInvested = Money.remainingCostAfterSell(
          totalInvestedPaise: existing!.totalInvestedPaise,
          oldQuantity: heldQty,
          soldQuantity: quantity,
        );
        nextHoldings = [
          ...state.holdings.where((h) => h.symbol != symbol),
          HoldingModel(
            symbol: symbol,
            quantity: remainingQty,
            totalInvestedPaise: remainingInvested,
          ),
        ];
      }
    }

    final order = TradeOrder(
      id: 'ORD-${DateTime.now().millisecondsSinceEpoch}',
      symbol: symbol,
      side: side,
      quantity: quantity,
      executionPricePaise: executionPricePaise,
      totalValuePaise: orderValuePaise,
      executedAt: DateTime.now(),
    );

    final nextOrders = [order, ...state.orders];
    emit(
      state.copyWith(
        walletBalancePaise: nextWallet,
        holdings: nextHoldings,
        orders: nextOrders,
      ),
    );
    _persistAll();
    return OrderExecutionResult.success(order);
  }

  /// Return a snapshot of holdings sorted according to current sort preference.
  List<HoldingModel> sortedHoldings(List<HoldingModel> input) {
    final copy = [...input];
    copy.sort((a, b) {
      int cmp;
      switch (state.sortField) {
        case HoldingsSortField.pnl:
          final pnlA = a.pnlPaise(_feed.currentQuote(a.symbol).ltpPaise);
          final pnlB = b.pnlPaise(_feed.currentQuote(b.symbol).ltpPaise);
          cmp = pnlA.compareTo(pnlB);
        case HoldingsSortField.currentValue:
          final valA =
              a.currentValuePaise(_feed.currentQuote(a.symbol).ltpPaise);
          final valB =
              b.currentValuePaise(_feed.currentQuote(b.symbol).ltpPaise);
          cmp = valA.compareTo(valB);
        case HoldingsSortField.symbol:
          cmp = a.symbol.compareTo(b.symbol);
      }
      if (cmp == 0) cmp = a.symbol.compareTo(b.symbol);
      return state.sortAscending ? cmp : -cmp;
    });
    return copy;
  }

  /// Reset simulated account to ₹5,00,000 balance with empty holdings & orders.
  void resetDemoAccount() {
    emit(
      const PortfolioState(
        walletBalancePaise: StocksCatalog.initialWalletBalancePaise,
        holdings: [],
        orders: [],
      ),
    );
    _persistAll();
  }

  void _persistAll() {
    _storage.saveWalletBalancePaise(state.walletBalancePaise);
    _storage.saveHoldings(state.holdings.map((h) => h.toJson()).toList());
    _storage.saveOrders(state.orders.map((o) => o.toJson()).toList());
  }
}

