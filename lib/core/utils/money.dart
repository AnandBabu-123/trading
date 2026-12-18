import 'package:intl/intl.dart';

/// Exact integer-paise money utilities (₹1.00 = 100 paise).
///
/// Storing prices, wallet balance, invested cost, and P&L in integer paise
/// prevents IEEE-754 floating-point drift (e.g., `0.1 + 0.2 != 0.3`) and
/// guarantees row sums match aggregate portfolio summaries to the last paise.
abstract final class Money {
  static const int paisePerRupee = 100;

  static final NumberFormat _inrFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _plainInrFormatter = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '',
    decimalDigits: 2,
  );

  /// Convert rupees (e.g. `2945.50`) into exact integer paise (`294550`).
  static int fromRupees(num rupees) => (rupees * paisePerRupee).round();

  /// Compute exact order value in paise (`quantity * unitPricePaise`).
  static int multiply(int quantity, int unitPricePaise) =>
      quantity * unitPricePaise;

  /// Compute proportional remaining cost basis after partial sell.
  static int remainingCostAfterSell({
    required int totalInvestedPaise,
    required int oldQuantity,
    required int soldQuantity,
  }) {
    if (soldQuantity >= oldQuantity || oldQuantity <= 0) return 0;
    final soldCost = (totalInvestedPaise * soldQuantity / oldQuantity).round();
    final remaining = totalInvestedPaise - soldCost;
    return remaining < 0 ? 0 : remaining;
  }

  /// Format integer paise as Indian Rupee currency (`₹2,945.50` / `-₹120.00`).
  static String formatPaise(int paise) {
    if (paise < 0) {
      return '-₹${_plainInrFormatter.format(paise.abs() / paisePerRupee).trim()}';
    }
    return _inrFormatter.format(paise / paisePerRupee);
  }

  /// Format integer paise with explicit `+` or `-` prefix (`+₹124.50` / `-₹42.10`).
  static String formatSignedPaise(int paise) {
    final absFormatted =
        _plainInrFormatter.format(paise.abs() / paisePerRupee).trim();
    if (paise > 0) return '+₹$absFormatted';
    if (paise < 0) return '-₹$absFormatted';
    return '₹0.00';
  }

  /// Compute signed percentage change string (`+1.45%`, `-0.82%`, `0.00%`).
  static String formatSignedPercent(int deltaPaise, int basePaise) {
    final pct = percentChange(deltaPaise, basePaise);
    if (pct > 0) return '+${pct.toStringAsFixed(2)}%';
    if (pct < 0) return '${pct.toStringAsFixed(2)}%';
    return '0.00%';
  }

  /// Calculate exact percentage ratio (`delta / base * 100`).
  static double percentChange(int deltaPaise, int basePaise) {
    if (basePaise == 0) return 0.0;
    return (deltaPaise / basePaise) * 100.0;
  }
}

