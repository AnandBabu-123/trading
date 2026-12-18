import 'package:trading_app/core/utils/money.dart';

/// Direction of the most recent price movement.
enum PriceMove { up, down, none }

/// Immutable live quote snapshot for a single stock.
class StockQuote {
  final String symbol;
  final String companyName;
  final String sector;
  final int openPricePaise;
  final int ltpPaise;
  final int previousLtpPaise;
  final PriceMove lastMove;
  final int tickSequence;
  final DateTime updatedAt;

  const StockQuote({
    required this.symbol,
    required this.companyName,
    required this.sector,
    required this.openPricePaise,
    required this.ltpPaise,
    required this.previousLtpPaise,
    required this.lastMove,
    required this.tickSequence,
    required this.updatedAt,
  });

  int get changePaise => ltpPaise - openPricePaise;

  double get changePercent => Money.percentChange(changePaise, openPricePaise);

  bool get isGain => changePaise >= 0;

  StockQuote copyWithTick({
    required int newLtpPaise,
    required DateTime timestamp,
  }) {
    final PriceMove move;
    if (newLtpPaise > ltpPaise) {
      move = PriceMove.up;
    } else if (newLtpPaise < ltpPaise) {
      move = PriceMove.down;
    } else {
      move = PriceMove.none;
    }

    return StockQuote(
      symbol: symbol,
      companyName: companyName,
      sector: sector,
      openPricePaise: openPricePaise,
      ltpPaise: newLtpPaise,
      previousLtpPaise: ltpPaise,
      lastMove: move,
      tickSequence: tickSequence + 1,
      updatedAt: timestamp,
    );
  }
}

