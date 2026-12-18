import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/watchlist/bloc/watchlist_cubit.dart';

void main() {
  group('MarketFeedService', () {
    test('provides single-source quotes for all 10 stocks and isolates symbol updates', () {
      final feed = MarketFeedService(autoStart: false);
      expect(feed.allQuotes.length, 10);
      expect(StocksCatalog.symbols.length, 10);

      int relianceNotifications = 0;
      int tcsNotifications = 0;

      feed.quoteListenable('RELIANCE').addListener(() => relianceNotifications++);
      feed.quoteListenable('TCS').addListener(() => tcsNotifications++);

      feed.emitSingleTickForSymbol('RELIANCE', 300000);

      expect(relianceNotifications, 1);
      expect(tcsNotifications, 0);
      expect(feed.currentQuote('RELIANCE').ltpPaise, 300000);

      feed.setTicksPerSecPerStock(5);
      expect(feed.totalTicksPerSecond, 50);

      feed.dispose();
    });
  });

  group('WatchlistCubit CRUD, reorder & persistence', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('creates, renames, adds, reorders, removes, and persists across restart', () async {
      final storage = await LocalStorageService.create();
      final cubit = WatchlistCubit(storage);

      expect(cubit.state.watchlists.length, 2);

      // Create new empty watchlist
      cubit.createWatchlist('Tech Picks');
      final createdId = cubit.state.activeWatchlist!.id;
      expect(cubit.state.activeWatchlist!.name, 'Tech Picks');
      expect(cubit.state.activeWatchlist!.symbols, isEmpty);

      // Rename watchlist
      cubit.renameWatchlist(createdId, 'IT Basket');
      expect(cubit.state.activeWatchlist!.name, 'IT Basket');

      // Add stocks & deduplicate
      cubit.addStock(createdId, 'TCS');
      cubit.addStock(createdId, 'INFY');
      cubit.addStock(createdId, 'TCS'); // ignored duplicate
      expect(cubit.state.activeWatchlist!.symbols, ['TCS', 'INFY']);

      // Reorder: drag index 0 (`TCS`) below index 1 (`INFY`) -> Flutter newIndex=2
      cubit.reorderStocks(createdId, 0, 2);
      expect(cubit.state.activeWatchlist!.symbols, ['INFY', 'TCS']);

      // Remove stock
      cubit.removeStock(createdId, 'INFY');
      expect(cubit.state.activeWatchlist!.symbols, ['TCS']);

      await cubit.close();

      // Rehydrate simulating cold app restart
      final freshStorage = await LocalStorageService.create();
      final freshCubit = WatchlistCubit(freshStorage);
      expect(freshCubit.state.activeWatchlist!.name, 'IT Basket');
      expect(freshCubit.state.activeWatchlist!.symbols, ['TCS']);

      // Delete watchlist
      freshCubit.deleteWatchlist(createdId);
      expect(
        freshCubit.state.watchlists.any((w) => w.id == createdId),
        isFalse,
      );
      await freshCubit.close();
    });
  });
}

