import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';
import 'package:trading_app/features/watchlist/bloc/watchlist_state.dart';
import 'package:trading_app/features/watchlist/models/watchlist_model.dart';

/// Manages multiple user watchlists (create, rename, delete, add/remove/reorder)
/// with synchronous UI updates and persistent storage across restarts.
class WatchlistCubit extends Cubit<WatchlistState> {
  final LocalStorageService _storage;

  WatchlistCubit(this._storage)
      : super(
          const WatchlistState(
            watchlists: [],
            activeWatchlistId: null,
          ),
        ) {
    _hydrate();
  }

  void _hydrate() {
    final stored = _storage.loadWatchlists();
    if (stored == null) {
      const defaults = [
        WatchlistModel(
          id: 'wl_default_1',
          name: 'Nifty Core',
          symbols: ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'ITC'],
        ),
        WatchlistModel(
          id: 'wl_default_2',
          name: 'Banking & Telecom',
          symbols: ['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK', 'BHARTIARTL'],
        ),
      ];
      emit(
        const WatchlistState(
          watchlists: defaults,
          activeWatchlistId: 'wl_default_1',
        ),
      );
      _persist();
      return;
    }

    final validSet = StocksCatalog.bySymbol;
    final parsed = stored
        .map(WatchlistModel.fromJson)
        .map(
          (wl) => wl.copyWith(
            symbols: wl.symbols
                .where(validSet.containsKey)
                .toSet()
                .toList(),
          ),
        )
        .toList();

    final savedActiveId = _storage.loadActiveWatchlistId();
    final activeId = parsed.any((w) => w.id == savedActiveId)
        ? savedActiveId
        : (parsed.isNotEmpty ? parsed.first.id : null);

    emit(WatchlistState(watchlists: parsed, activeWatchlistId: activeId));
  }

  void selectWatchlist(String watchlistId) {
    if (state.activeWatchlistId == watchlistId) return;
    emit(state.copyWith(activeWatchlistId: watchlistId));
    _storage.saveActiveWatchlistId(watchlistId);
  }

  void createWatchlist(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return;

    final created = WatchlistModel(
      id: 'wl_${DateTime.now().microsecondsSinceEpoch}',
      name: clean,
      symbols: const [],
    );

    final next = [...state.watchlists, created];
    emit(WatchlistState(watchlists: next, activeWatchlistId: created.id));
    _persist();
  }

  void renameWatchlist(String watchlistId, String newName) {
    final clean = newName.trim();
    if (clean.isEmpty) return;

    final next = state.watchlists
        .map((w) => w.id == watchlistId ? w.copyWith(name: clean) : w)
        .toList();
    emit(state.copyWith(watchlists: next));
    _persist();
  }

  void deleteWatchlist(String watchlistId) {
    final next =
        state.watchlists.where((w) => w.id != watchlistId).toList();
    final String? nextActive = next.isEmpty
        ? null
        : (state.activeWatchlistId == watchlistId
            ? next.first.id
            : state.activeWatchlistId);

    emit(
      WatchlistState(
        watchlists: next,
        activeWatchlistId: nextActive,
      ),
    );
    _persist();
  }

  void setStocksForWatchlist(String watchlistId, List<String> newSymbols) {
    final validSet = StocksCatalog.bySymbol;
    final cleanSymbols = <String>[];
    final seen = <String>{};
    for (final s in newSymbols) {
      if (validSet.containsKey(s) && seen.add(s)) {
        cleanSymbols.add(s);
      }
    }

    final next = state.watchlists
        .map((w) => w.id == watchlistId ? w.copyWith(symbols: cleanSymbols) : w)
        .toList();
    emit(state.copyWith(watchlists: next));
    _persist();
  }

  void addStock(String watchlistId, String symbol) {
    if (!StocksCatalog.bySymbol.containsKey(symbol)) return;
    final target =
        state.watchlists.where((w) => w.id == watchlistId).firstOrNull;
    if (target == null || target.symbols.contains(symbol)) return;

    setStocksForWatchlist(watchlistId, [...target.symbols, symbol]);
  }

  void removeStock(String watchlistId, String symbol) {
    final target =
        state.watchlists.where((w) => w.id == watchlistId).firstOrNull;
    if (target == null) return;

    final updated = target.symbols.where((s) => s != symbol).toList();
    setStocksForWatchlist(watchlistId, updated);
  }

  void reorderStocks(String watchlistId, int oldIndex, int newIndex) {
    final target =
        state.watchlists.where((w) => w.id == watchlistId).firstOrNull;
    if (target == null) return;

    final items = [...target.symbols];
    if (oldIndex < 0 || oldIndex >= items.length) return;
    int targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    if (targetIndex < 0 || targetIndex >= items.length) return;

    final moved = items.removeAt(oldIndex);
    items.insert(targetIndex, moved);

    final next = state.watchlists
        .map((w) => w.id == watchlistId ? w.copyWith(symbols: items) : w)
        .toList();
    emit(state.copyWith(watchlists: next));
    _persist();
  }

  void _persist() {
    _storage.saveWatchlists(state.watchlists.map((w) => w.toJson()).toList());
    _storage.saveActiveWatchlistId(state.activeWatchlistId);
  }
}

