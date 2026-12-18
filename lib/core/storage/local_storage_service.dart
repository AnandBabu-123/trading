import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists watchlists, wallet balance, holdings, and order history locally
/// using SharedPreferences JSON serialization.
class LocalStorageService {
  static const String _watchlistsKey = 'trading_app_watchlists_v1';
  static const String _activeWatchlistKey = 'trading_app_active_watchlist_v1';
  static const String _walletKey = 'trading_app_wallet_paise_v1';
  static const String _holdingsKey = 'trading_app_holdings_v1';
  static const String _ordersKey = 'trading_app_orders_v1';

  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  static Future<LocalStorageService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalStorageService(prefs);
  }

  List<Map<String, dynamic>>? loadWatchlists() => _readJsonList(_watchlistsKey);

  Future<void> saveWatchlists(List<Map<String, dynamic>> watchlists) async {
    await _prefs.setString(_watchlistsKey, jsonEncode(watchlists));
  }

  String? loadActiveWatchlistId() => _prefs.getString(_activeWatchlistKey);

  Future<void> saveActiveWatchlistId(String? id) async {
    if (id == null) {
      await _prefs.remove(_activeWatchlistKey);
    } else {
      await _prefs.setString(_activeWatchlistKey, id);
    }
  }

  int? loadWalletBalancePaise() => _prefs.getInt(_walletKey);

  Future<void> saveWalletBalancePaise(int paise) async {
    await _prefs.setInt(_walletKey, paise);
  }

  List<Map<String, dynamic>>? loadHoldings() => _readJsonList(_holdingsKey);

  Future<void> saveHoldings(List<Map<String, dynamic>> holdings) async {
    await _prefs.setString(_holdingsKey, jsonEncode(holdings));
  }

  List<Map<String, dynamic>>? loadOrders() => _readJsonList(_ordersKey);

  Future<void> saveOrders(List<Map<String, dynamic>> orders) async {
    await _prefs.setString(_ordersKey, jsonEncode(orders));
  }

  List<Map<String, dynamic>>? _readJsonList(String key) {
    final raw = _prefs.getString(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return null;
    }
  }
}

