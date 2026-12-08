import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/trade/models/trade_order.dart';

/// Order execution receipt shown right after a valid Buy or Sell order submits.
class OrderConfirmationScreen extends StatelessWidget {
  final TradeOrder order;
  final VoidCallback? onGoToHoldings;
  final VoidCallback? onOpenOrderHistory;

  const OrderConfirmationScreen({
    super.key,
    required this.order,
    this.onGoToHoldings,
    this.onOpenOrderHistory,
  });

  @override
  Widget build(BuildContext context) {
    final isBuy = order.side == OrderSide.buy;
    final info = StocksCatalog.bySymbol[order.symbol];
    final sideColor = isBuy ? AppTheme.gainGreen : AppTheme.lossRed;
    final formattedTime =
        DateFormat('dd MMM yyyy, hh:mm:ss a').format(order.executedAt);

    return Scaffold(
      appBar: AppBar(title: const Text('Order Executed')),
      body: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 40),
            child: IntrinsicHeight(
              child: Column(
                children: [
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: sideColor.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check_circle_rounded,
                      size: 56,
                      color: sideColor,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '${isBuy ? "BUY" : "SELL"} ORDER FILLED',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.0,
                      color: sideColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${order.quantity} × ${order.symbol}',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                      fontFeatures: AppTheme.tabularNumbers,
                    ),
                  ),
                  if (info != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      info.companyName,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          _row('Order ID', order.id),
                          const Divider(height: 18),
                          _row(
                            'Order Type',
                            'Market ${isBuy ? "Buy" : "Sell"}',
                          ),
                          const Divider(height: 18),
                          _row('Quantity', '${order.quantity} shares'),
                          const Divider(height: 18),
                          _row(
                            'Execution LTP',
                            Money.formatPaise(order.executionPricePaise),
                          ),
                          const Divider(height: 18),
                          _row(
                            isBuy ? 'Amount Debited' : 'Proceeds Credited',
                            Money.formatPaise(order.totalValuePaise),
                            highlight: true,
                          ),
                          const Divider(height: 18),
                          _row('Timestamp', formattedTime),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Spacer(),
                  SafeArea(
                    top: false,
                    child: Row(
                      children: [
                        if (onOpenOrderHistory != null) ...[
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: onOpenOrderHistory,
                              child: const Text('Order History'),
                            ),
                          ),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.accentBlue,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(context, true);
                              onGoToHoldings?.call();
                            },
                            child: Text(
                              onGoToHoldings != null ? 'View Holdings' : 'Done',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool highlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(fontSize: 13, color: AppTheme.textMuted)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: highlight ? FontWeight.w800 : FontWeight.w600,
            color: AppTheme.textPrimary,
            fontFeatures: AppTheme.tabularNumbers,
          ),
        ),
      ],
    );
  }
}
