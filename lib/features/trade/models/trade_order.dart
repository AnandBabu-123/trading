/// Buy or Sell side for a market order.
enum OrderSide { buy, sell }

/// Immutable executed market order record persisted across app restarts.
class TradeOrder {
  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;
  final int executionPricePaise;
  final int totalValuePaise;
  final DateTime executedAt;

  const TradeOrder({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.executionPricePaise,
    required this.totalValuePaise,
    required this.executedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'quantity': quantity,
        'executionPricePaise': executionPricePaise,
        'totalValuePaise': totalValuePaise,
        'executedAt': executedAt.toIso8601String(),
      };

  factory TradeOrder.fromJson(Map<String, dynamic> json) {
    final sideStr = json['side']?.toString() ?? 'buy';
    return TradeOrder(
      id: json['id']?.toString() ?? '',
      symbol: json['symbol']?.toString() ?? '',
      side: sideStr == 'sell' ? OrderSide.sell : OrderSide.buy,
      quantity: (json['quantity'] as num?)?.toInt() ?? 0,
      executionPricePaise: (json['executionPricePaise'] as num?)?.toInt() ?? 0,
      totalValuePaise: (json['totalValuePaise'] as num?)?.toInt() ?? 0,
      executedAt: DateTime.tryParse(json['executedAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

