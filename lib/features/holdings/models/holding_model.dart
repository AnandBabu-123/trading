import 'package:trading_app/core/utils/money.dart';

/// Persisted portfolio holding for a single stock.
///
/// Tracks exact integer [totalInvestedPaise] so weighted average cost and
/// aggregate portfolio sums remain free of floating-point rounding drift.
class HoldingModel {
  final String symbol;
  final int quantity;
  final int totalInvestedPaise;

  const HoldingModel({
    required this.symbol,
    required this.quantity,
    required this.totalInvestedPaise,
  });

  /// Weighted average buy cost per share in integer paise.
  int get avgCostPaise =>
      quantity <= 0 ? 0 : (totalInvestedPaise / quantity).round();

  int currentValuePaise(int ltpPaise) => Money.multiply(quantity, ltpPaise);

  int pnlPaise(int ltpPaise) => currentValuePaise(ltpPaise) - totalInvestedPaise;

  double pnlPercent(int ltpPaise) =>
      Money.percentChange(pnlPaise(ltpPaise), totalInvestedPaise);

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'quantity': quantity,
        'totalInvestedPaise': totalInvestedPaise,
      };

  factory HoldingModel.fromJson(Map<String, dynamic> json) {
    return HoldingModel(
      symbol: json['symbol']?.toString() ?? '',
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      totalInvestedPaise: (json['totalInvestedPaise'] as num?)?.toInt() ?? 0,
    );
  }
}

