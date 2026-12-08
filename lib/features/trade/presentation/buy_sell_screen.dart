import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_cubit.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_state.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/market/models/stock_quote.dart';
import 'package:trading_app/features/market/presentation/widgets/live_price_cell.dart';
import 'package:trading_app/features/trade/models/trade_order.dart';
import 'package:trading_app/features/trade/presentation/order_confirmation_screen.dart';
import 'package:trading_app/features/trade/presentation/order_history_screen.dart';

/// Feature 3: Simulated market Buy/Sell order ticket.
///
/// Updates live LTP and projected order value in real time as market ticks arrive,
/// strictly validates integer quantity against wallet balance (Buy) or held
/// shares (Sell), and submits at current LTP on confirmation.
class BuySellTicketView extends StatefulWidget {
  final MarketFeedService feed;
  final String initialSymbol;
  final OrderSide initialSide;
  final bool closeOnConfirm;
  final VoidCallback? onNavigateToHoldings;

  const BuySellTicketView({
    super.key,
    required this.feed,
    required this.initialSymbol,
    this.initialSide = OrderSide.buy,
    this.closeOnConfirm = false,
    this.onNavigateToHoldings,
  });

  @override
  State<BuySellTicketView> createState() => _BuySellTicketViewState();
}

class _BuySellTicketViewState extends State<BuySellTicketView> {
  final TextEditingController _qtyController = TextEditingController(text: '1');
  late String _selectedSymbol;
  late OrderSide _side;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _selectedSymbol = StocksCatalog.bySymbol.containsKey(widget.initialSymbol)
        ? widget.initialSymbol
        : StocksCatalog.all.first.symbol;
    _side = widget.initialSide;
  }

  @override
  void didUpdateWidget(covariant BuySellTicketView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSymbol != widget.initialSymbol &&
        StocksCatalog.bySymbol.containsKey(widget.initialSymbol)) {
      setState(() {
        _selectedSymbol = widget.initialSymbol;
        _submitError = null;
      });
    }
    if (oldWidget.initialSide != widget.initialSide) {
      setState(() {
        _side = widget.initialSide;
        _submitError = null;
      });
    }
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  /// Strictly allow positive whole integers; rejects decimals (`1.5`), `0`, negatives.
  ({int? qty, String? error}) _parseQuantity(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (qty: null, error: 'Enter quantity (positive whole number)');
    }
    if (trimmed.contains('.') || trimmed.contains(',')) {
      return (
        qty: null,
        error: 'Fractional quantities are not allowed (whole shares only)',
      );
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null || parsed <= 0) {
      return (qty: null, error: 'Quantity must be at least 1');
    }
    return (qty: parsed, error: null);
  }

  void _setQuickQty(int value) {
    _qtyController.text = value.toString();
    _qtyController.selection = TextSelection.fromPosition(
      TextPosition(offset: _qtyController.text.length),
    );
    setState(() => _submitError = null);
  }

  Future<void> _handleSubmit(BuildContext context) async {
    final parsed = _parseQuantity(_qtyController.text);
    if (parsed.qty == null) {
      setState(() => _submitError = parsed.error);
      return;
    }

    final cubit = context.read<PortfolioCubit>();
    final result = cubit.placeMarketOrder(
      symbol: _selectedSymbol,
      side: _side,
      quantity: parsed.qty!,
    );

    if (!result.isSuccess || result.order == null) {
      setState(
        () => _submitError = result.errorMessage ?? 'Could not place order.',
      );
      return;
    }

    setState(() => _submitError = null);
    final navigator = Navigator.of(context);
    final confirmedDone = await navigator.push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: OrderConfirmationScreen(
            order: result.order!,
            onGoToHoldings: widget.onNavigateToHoldings,
            onOpenOrderHistory: () {
              navigator.push(
                MaterialPageRoute(
                  builder: (_) => BlocProvider.value(
                    value: cubit,
                    child: const OrderHistoryScreen(),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );

    if (confirmedDone == true && widget.closeOnConfirm && mounted) {
      navigator.pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PortfolioCubit, PortfolioState>(
      builder: (context, portfolio) {
        final holding = portfolio.holdingFor(_selectedSymbol);
        final int heldQty = holding?.quantity ?? 0;
        final isBuy = _side == OrderSide.buy;
        final sideColor = isBuy ? AppTheme.gainGreen : AppTheme.lossRed;
        final parsedQty = _parseQuantity(_qtyController.text);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Account Summary Pill Row
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Available Balance',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textMuted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              Money.formatPaise(portfolio.walletBalancePaise),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                                fontFeatures: AppTheme.tabularNumbers,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 30,
                        color: AppTheme.borderSubtle,
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Held Qty',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$heldQty shares',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                              fontFeatures: AppTheme.tabularNumbers,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Instrument Picker + Live Quote Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: _selectedSymbol,
                                dropdownColor: AppTheme.bgElevated,
                                isExpanded: true,
                                items: StocksCatalog.all.map((stock) {
                                  return DropdownMenuItem(
                                    value: stock.symbol,
                                    child: Text(
                                      '${stock.symbol} — ${stock.companyName}',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() {
                                      _selectedSymbol = val;
                                      _submitError = null;
                                    });
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          LivePriceCell(
                            key: ValueKey('ticket_ltp_$_selectedSymbol'),
                            quoteListenable:
                                widget.feed.quoteListenable(_selectedSymbol),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Buy / Sell Segmented Selector
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppTheme.bgCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                child: Row(
                  children: [
                    _sideButton(
                      label: 'BUY',
                      selected: isBuy,
                      activeColor: AppTheme.gainGreen,
                      onTap: () => setState(() {
                        _side = OrderSide.buy;
                        _submitError = null;
                      }),
                    ),
                    _sideButton(
                      label: 'SELL',
                      selected: !isBuy,
                      activeColor: AppTheme.lossRed,
                      onTap: () => setState(() {
                        _side = OrderSide.sell;
                        _submitError = null;
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Quantity Input + Quick Presets + Real-time Order Value & Inline Validation
              ValueListenableBuilder<StockQuote>(
                valueListenable: widget.feed.quoteListenable(_selectedSymbol),
                builder: (context, liveQuote, _) {
                  final int ltpPaise = liveQuote.ltpPaise;
                  final int? validQty = parsedQty.qty;
                  final int projectedValuePaise = validQty == null
                      ? 0
                      : Money.multiply(validQty, ltpPaise);

                  String? inlineError = _submitError ?? parsedQty.error;
                  if (inlineError == null && validQty != null) {
                    if (isBuy &&
                        projectedValuePaise > portfolio.walletBalancePaise) {
                      inlineError =
                          'Order value exceeds available balance (${Money.formatPaise(portfolio.walletBalancePaise)})';
                    } else if (!isBuy && validQty > heldQty) {
                      inlineError = heldQty == 0
                          ? 'You do not hold any shares of $_selectedSymbol'
                          : 'Cannot sell $validQty shares (you only hold $heldQty)';
                    }
                  }

                  final int maxBuyable = ltpPaise <= 0
                      ? 0
                      : portfolio.walletBalancePaise ~/ ltpPaise;
                  final int maxQtyForSide = isBuy ? maxBuyable : heldQty;
                  final bool canSubmit =
                      validQty != null && inlineError == null;

                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text(
                            'Market Order • Quantity (Shares)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _qtyController,
                            keyboardType: const TextInputType.numberWithOptions(
                              signed: true,
                              decimal: true,
                            ),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              fontFeatures: AppTheme.tabularNumbers,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Enter quantity',
                              errorText: inlineError,
                              errorMaxLines: 2,
                              suffixText: 'QTY',
                            ),
                            onChanged: (_) =>
                                setState(() => _submitError = null),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final preset in const [1, 5, 10, 25])
                                ActionChip(
                                  backgroundColor: AppTheme.bgElevated,
                                  label: Text(
                                    '$preset',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontFeatures: AppTheme.tabularNumbers,
                                    ),
                                  ),
                                  onPressed: () => _setQuickQty(preset),
                                ),
                              if (maxQtyForSide > 0)
                                ActionChip(
                                  backgroundColor:
                                      AppTheme.accentBlue.withValues(alpha: 0.16),
                                  label: Text(
                                    'Max ($maxQtyForSide)',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.accentBlue,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: AppTheme.tabularNumbers,
                                    ),
                                  ),
                                  onPressed: () => _setQuickQty(maxQtyForSide),
                                ),
                            ],
                          ),
                          const Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Live Execution Price (LTP)',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              Text(
                                Money.formatPaise(ltpPaise),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary,
                                  fontFeatures: AppTheme.tabularNumbers,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Projected Order Value',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              Text(
                                Money.formatPaise(projectedValuePaise),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                  fontFeatures: AppTheme.tabularNumbers,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: sideColor,
                              disabledBackgroundColor:
                                  AppTheme.borderSubtle,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 15),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed:
                                canSubmit ? () => _handleSubmit(context) : null,
                            child: Text(
                              isBuy
                                  ? 'Place Market Buy • $_selectedSymbol'
                                  : 'Place Market Sell • $_selectedSymbol',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sideButton({
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? activeColor.withValues(alpha: 0.2)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: selected ? Border.all(color: activeColor, width: 1.2) : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: selected ? activeColor : AppTheme.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pushed route wrapper when opening Buy/Sell Ticket from Watchlist, Market, or Holdings.
class BuySellScreen extends StatelessWidget {
  final MarketFeedService feed;
  final String initialSymbol;
  final OrderSide initialSide;
  final VoidCallback? onNavigateToHoldings;

  const BuySellScreen({
    super.key,
    required this.feed,
    required this.initialSymbol,
    this.initialSide = OrderSide.buy,
    this.onNavigateToHoldings,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Trade $initialSymbol'),
        actions: [
          IconButton(
            tooltip: 'Order History',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () {
              final cubit = context.read<PortfolioCubit>();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BlocProvider.value(
                    value: cubit,
                    child: const OrderHistoryScreen(),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: BuySellTicketView(
        feed: feed,
        initialSymbol: initialSymbol,
        initialSide: initialSide,
        closeOnConfirm: true,
        onNavigateToHoldings: onNavigateToHoldings,
      ),
    );
  }
}
