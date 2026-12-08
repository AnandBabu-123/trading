import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/features/market/models/stock_quote.dart';

/// Named presets for configuring mock market tick throughput.
enum TickRatePreset {
  paused('Paused', 0),
  normal('1/s (10 ticks/s)', 1),
  fast('3/s (30 ticks/s)', 3),
  stress('5/s (50 ticks/s)', 5),
  extreme('10/s (100 ticks/s)', 10);

  final String label;
  final int ticksPerSecPerStock;

  const TickRatePreset(this.label, this.ticksPerSecPerStock);
}

/// Single source of truth for simulated real-time market data across the app.
///
/// Each of the 10 symbols owns an isolated [ValueNotifier<StockQuote>] so UI
/// rows listen only to their specific stock and avoid full-list rebuilds under
/// 50–100+ ticks/sec stress loads.
class MarketFeedService {
  static const int tickStepPaise = 5; // ₹0.05 exchange tick size

  final Random _random;
  final Map<String, ValueNotifier<StockQuote>> _quoteNotifiers = {};
  final List<String> _symbols = StocksCatalog.symbols;

  /// Configurable ticks per second *per stock* (default: 1/sec/stock = 10/sec overall).
  final ValueNotifier<int> ticksPerSecPerStock;

  /// Coalesced notifier for portfolio aggregate P&L & rank updates (capped at ~10Hz under load).
  final ValueNotifier<int> portfolioTickNotifier = ValueNotifier<int>(0);

  /// Rolling counter exposed to the Market screen to visualize actual throughput.
  final ValueNotifier<int> emittedTicksTotal = ValueNotifier<int>(0);

  Timer? _tickTimer;
  Timer? _portfolioDebounceTimer;
  int _roundRobinIndex = 0;
  bool _pendingPortfolioFlush = false;
  bool _disposed = false;

  MarketFeedService({
    int initialTicksPerSecPerStock = 1,
    bool autoStart = true,
    Random? random,
  })  : _random = random ?? Random(),
        ticksPerSecPerStock = ValueNotifier<int>(
          initialTicksPerSecPerStock.clamp(0, 15),
        ) {
    final now = DateTime.now();
    for (final stock in StocksCatalog.all) {
      _quoteNotifiers[stock.symbol] = ValueNotifier<StockQuote>(
        StockQuote(
          symbol: stock.symbol,
          companyName: stock.companyName,
          sector: stock.sector,
          openPricePaise: stock.basePricePaise,
          ltpPaise: stock.basePricePaise,
          previousLtpPaise: stock.basePricePaise,
          lastMove: PriceMove.none,
          tickSequence: 0,
          updatedAt: now,
        ),
      );
    }

    if (autoStart) {
      _restartTimer();
    }
  }

  /// Total aggregate ticks emitted per second across all 10 stocks.
  int get totalTicksPerSecond => ticksPerSecPerStock.value * _symbols.length;

  /// Stream-like [ValueListenable] bound to a single stock symbol.
  ValueListenable<StockQuote> quoteListenable(String symbol) {
    final notifier = _quoteNotifiers[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown stock symbol');
    }
    return notifier;
  }

  /// Current synchronous LTP snapshot in paise (evaluated at order submission time).
  StockQuote currentQuote(String symbol) => quoteListenable(symbol).value;

  List<StockQuote> get allQuotes =>
      _symbols.map((s) => _quoteNotifiers[s]!.value).toList(growable: false);

  /// Update the simulated tick rate (`0..15` ticks/sec per stock).
  void setTicksPerSecPerStock(int rate) {
    if (_disposed) return;
    final clamped = rate.clamp(0, 15);
    if (ticksPerSecPerStock.value == clamped && _tickTimer != null) return;
    ticksPerSecPerStock.value = clamped;
    _restartTimer();
  }

  /// Emit a single staggered tick batch manually (useful for deterministic testing).
  void emitSingleTickForSymbol(String symbol, [int? overrideLtpPaise]) {
    if (_disposed) return;
    final notifier = _quoteNotifiers[symbol];
    if (notifier == null) return;

    final current = notifier.value;
    final nextPrice = overrideLtpPaise ?? _computeNextPricePaise(current);
    notifier.value = current.copyWithTick(
      newLtpPaise: nextPrice,
      timestamp: DateTime.now(),
    );
    emittedTicksTotal.value = emittedTicksTotal.value + 1;
    _schedulePortfolioNotify();
  }

  void _restartTimer() {
    _tickTimer?.cancel();
    _tickTimer = null;

    final perStock = ticksPerSecPerStock.value;
    if (perStock <= 0 || _disposed) return;

    final totalPerSec = perStock * _symbols.length;
    // Cap timer frequency at ~50Hz (20ms) and batch symbols smoothly at stress rates (60–150 ticks/s)
    // so Flutter's frame loop never gets flooded with sub-10ms timers.
    const int minIntervalMs = 20;
    final int idealIntervalMs = (1000 / totalPerSec).round();
    final int intervalMs = idealIntervalMs < minIntervalMs ? minIntervalMs : idealIntervalMs;
    final int symbolsPerTimer =
        (totalPerSec * intervalMs / 1000).round().clamp(1, _symbols.length);

    _tickTimer = Timer.periodic(Duration(milliseconds: intervalMs), (_) {
      if (_disposed) return;
      final now = DateTime.now();
      for (int i = 0; i < symbolsPerTimer; i++) {
        final symbol = _symbols[_roundRobinIndex % _symbols.length];
        _roundRobinIndex = (_roundRobinIndex + 1) % _symbols.length;

        final notifier = _quoteNotifiers[symbol]!;
        final current = notifier.value;
        notifier.value = current.copyWithTick(
          newLtpPaise: _computeNextPricePaise(current),
          timestamp: now,
        );
      }
      emittedTicksTotal.value = emittedTicksTotal.value + symbolsPerTimer;
      _schedulePortfolioNotify();
    });
  }

  /// Coalesce portfolio summary notifications to ~10Hz during high-frequency bursts
  /// while firing promptly under low tick rates.
  void _schedulePortfolioNotify() {
    _pendingPortfolioFlush = true;
    if (ticksPerSecPerStock.value <= 1) {
      _flushPortfolioNotify();
      return;
    }
    if (_portfolioDebounceTimer?.isActive ?? false) return;
    _portfolioDebounceTimer = Timer(const Duration(milliseconds: 100), () {
      _flushPortfolioNotify();
    });
  }

  void _flushPortfolioNotify() {
    if (_disposed || !_pendingPortfolioFlush) return;
    _pendingPortfolioFlush = false;
    portfolioTickNotifier.value = portfolioTickNotifier.value + 1;
  }

  int _computeNextPricePaise(StockQuote quote) {
    final open = quote.openPricePaise;
    final current = quote.ltpPaise;
    final minBound = (open * 0.4).round();
    final maxBound = (open * 1.8).round();

    // Small mean-reverting random walk in ±0.35% rounded to ₹0.05 tick steps.
    final driftBps = (_random.nextDouble() * 70) - 35; // -35 bps .. +35 bps
    int rawDelta = (current * (driftBps / 10000)).round();
    int snappedDelta = (rawDelta ~/ tickStepPaise) * tickStepPaise;

    if (snappedDelta == 0) {
      snappedDelta = _random.nextBool() ? tickStepPaise : -tickStepPaise;
    }

    int candidate = current + snappedDelta;
    if (candidate <= minBound) {
      candidate = current + tickStepPaise;
    } else if (candidate >= maxBound) {
      candidate = current - tickStepPaise;
    }
    return candidate;
  }

  void dispose() {
    _disposed = true;
    _tickTimer?.cancel();
    _portfolioDebounceTimer?.cancel();
    for (final notifier in _quoteNotifiers.values) {
      notifier.dispose();
    }
    ticksPerSecPerStock.dispose();
    portfolioTickNotifier.dispose();
    emittedTicksTotal.dispose();
  }
}
