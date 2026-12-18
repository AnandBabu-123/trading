import 'package:trading_app/features/watchlist/models/watchlist_model.dart';

class WatchlistState {
  final List<WatchlistModel> watchlists;
  final String? activeWatchlistId;

  const WatchlistState({
    required this.watchlists,
    required this.activeWatchlistId,
  });

  WatchlistModel? get activeWatchlist {
    if (watchlists.isEmpty) return null;
    for (final wl in watchlists) {
      if (wl.id == activeWatchlistId) return wl;
    }
    return watchlists.first;
  }

  WatchlistState copyWith({
    List<WatchlistModel>? watchlists,
    String? activeWatchlistId,
    bool clearActive = false,
  }) {
    return WatchlistState(
      watchlists: watchlists ?? this.watchlists,
      activeWatchlistId:
          clearActive ? null : (activeWatchlistId ?? this.activeWatchlistId),
    );
  }
}

