import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_cubit.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_state.dart';
import 'package:trading_app/features/holdings/models/holding_model.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/market/models/stock_quote.dart';

/// Feature 4: Portfolio Holdings view with live aggregate P&L summary,
/// per-holding live P&L (₹ and %), sortable rows (default P&L descending),
/// empty state, and tap-to-trade navigation.
class HoldingsScreen extends StatelessWidget {
  final MarketFeedService feed;
  final void Function(String symbol) onTradeStock;
  final VoidCallback onExploreMarket;

  const HoldingsScreen({
    super.key,
    required this.feed,
    required this.onTradeStock,
    required this.onExploreMarket,
  });

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PortfolioCubit, PortfolioState>(
      builder: (context, state) {
        if (state.holdings.isEmpty) {
          return _buildEmptyState(state.walletBalancePaise);
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: _AggregateSummaryCard(
                feed: feed,
                holdings: state.holdings,
                walletBalancePaise: state.walletBalancePaise,
              ),
            ),
            _buildSortBar(context, state),
            const Divider(),
            Expanded(
              child: _SortedHoldingsListView(
                feed: feed,
                holdings: state.holdings,
                sortField: state.sortField,
                sortAscending: state.sortAscending,
                onTradeStock: onTradeStock,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSortBar(BuildContext context, PortfolioState state) {
    final cubit = context.read<PortfolioCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          const Text(
            'Sort:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.textMuted,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _sortChip(
                    label: 'P&L',
                    field: HoldingsSortField.pnl,
                    activeField: state.sortField,
                    ascending: state.sortAscending,
                    onTap: () => cubit.setSort(HoldingsSortField.pnl),
                  ),
                  const SizedBox(width: 6),
                  _sortChip(
                    label: 'Symbol',
                    field: HoldingsSortField.symbol,
                    activeField: state.sortField,
                    ascending: state.sortAscending,
                    onTap: () => cubit.setSort(HoldingsSortField.symbol),
                  ),
                  const SizedBox(width: 6),
                  _sortChip(
                    label: 'Current Value',
                    field: HoldingsSortField.currentValue,
                    activeField: state.sortField,
                    ascending: state.sortAscending,
                    onTap: () => cubit.setSort(HoldingsSortField.currentValue),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sortChip({
    required String label,
    required HoldingsSortField field,
    required HoldingsSortField activeField,
    required bool ascending,
    required VoidCallback onTap,
  }) {
    final selected = field == activeField;
    return ChoiceChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.white : AppTheme.textMuted,
            ),
          ),
          if (selected) ...[
            const SizedBox(width: 3),
            Icon(
              ascending ? Icons.arrow_upward : Icons.arrow_downward,
              size: 13,
              color: Colors.white,
            ),
          ],
        ],
      ),
      selected: selected,
      selectedColor: AppTheme.accentBlue,
      backgroundColor: AppTheme.bgCard,
      visualDensity: VisualDensity.compact,
      onSelected: (_) => onTap(),
    );
  }

  Widget _buildEmptyState(int walletPaise) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.pie_chart_outline_rounded,
              size: 52,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            const Text(
              'No holdings yet',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Available cash: ${Money.formatPaise(walletPaise)}. Buy shares from Watchlist, Market, or Trade.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style:
                  FilledButton.styleFrom(backgroundColor: AppTheme.accentBlue),
              onPressed: onExploreMarket,
              icon: const Icon(Icons.trending_up_rounded),
              label: const Text('Explore Live Market'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Top aggregate card listening to [MarketFeedService.portfolioTickNotifier]
/// so totals equal the exact sum of holding rows at every tick snapshot.
class _AggregateSummaryCard extends StatelessWidget {
  final MarketFeedService feed;
  final List<HoldingModel> holdings;
  final int walletBalancePaise;

  const _AggregateSummaryCard({
    required this.feed,
    required this.holdings,
    required this.walletBalancePaise,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: feed.portfolioTickNotifier,
      builder: (context, _, _) {
        int totalInvestedPaise = 0;
        int totalCurrentPaise = 0;
        for (final h in holdings) {
          totalInvestedPaise += h.totalInvestedPaise;
          totalCurrentPaise +=
              h.currentValuePaise(feed.currentQuote(h.symbol).ltpPaise);
        }

        final int totalPnlPaise = totalCurrentPaise - totalInvestedPaise;
        final bool isProfit = totalPnlPaise >= 0;
        final Color pnlColor = isProfit ? AppTheme.gainGreen : AppTheme.lossRed;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'INVESTED',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          Money.formatPaise(totalInvestedPaise),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                            fontFeatures: AppTheme.tabularNumbers,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Text(
                          'CURRENT VALUE',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          Money.formatPaise(totalCurrentPaise),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                            fontFeatures: AppTheme.tabularNumbers,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total P&L',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Text(
                      '${Money.formatSignedPaise(totalPnlPaise)} (${Money.formatSignedPercent(totalPnlPaise, totalInvestedPaise)})',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: pnlColor,
                        fontFeatures: AppTheme.tabularNumbers,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Holdings: ${holdings.length}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Text(
                      'Cash Balance: ${Money.formatPaise(walletBalancePaise)}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                        fontFeatures: AppTheme.tabularNumbers,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Manages live rank ordering for holdings without rebuilding rows unless
/// sort order actually swaps (while each row's numbers tick per symbol).
class _SortedHoldingsListView extends StatefulWidget {
  final MarketFeedService feed;
  final List<HoldingModel> holdings;
  final HoldingsSortField sortField;
  final bool sortAscending;
  final void Function(String symbol) onTradeStock;

  const _SortedHoldingsListView({
    required this.feed,
    required this.holdings,
    required this.sortField,
    required this.sortAscending,
    required this.onTradeStock,
  });

  @override
  State<_SortedHoldingsListView> createState() =>
      _SortedHoldingsListViewState();
}

class _SortedHoldingsListViewState extends State<_SortedHoldingsListView> {
  late List<HoldingModel> _orderedHoldings;

  @override
  void initState() {
    super.initState();
    _orderedHoldings = _computeSorted();
    widget.feed.portfolioTickNotifier.addListener(_onPortfolioTick);
  }

  @override
  void didUpdateWidget(covariant _SortedHoldingsListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdings != widget.holdings ||
        oldWidget.sortField != widget.sortField ||
        oldWidget.sortAscending != widget.sortAscending) {
      _orderedHoldings = _computeSorted();
    }
  }

  @override
  void dispose() {
    widget.feed.portfolioTickNotifier.removeListener(_onPortfolioTick);
    super.dispose();
  }

  List<HoldingModel> _computeSorted() =>
      context.read<PortfolioCubit>().sortedHoldings(widget.holdings);

  void _onPortfolioTick() {
    // Symbol order does not change when ticks move.
    if (widget.sortField == HoldingsSortField.symbol) return;

    final nextSorted = _computeSorted();
    if (_orderDiffers(_orderedHoldings, nextSorted)) {
      setState(() => _orderedHoldings = nextSorted);
    }
  }

  bool _orderDiffers(List<HoldingModel> a, List<HoldingModel> b) {
    if (a.length != b.length) return true;
    for (int i = 0; i < a.length; i++) {
      if (a[i].symbol != b[i].symbol) return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: _orderedHoldings.length,
      separatorBuilder: (_, _) => const Divider(),
      itemBuilder: (context, index) {
        final holding = _orderedHoldings[index];
        return _HoldingRow(
          key: ValueKey('holding_${holding.symbol}'),
          feed: widget.feed,
          holding: holding,
          onTap: () => widget.onTradeStock(holding.symbol),
        );
      },
    );
  }
}

class _HoldingRow extends StatelessWidget {
  final MarketFeedService feed;
  final HoldingModel holding;
  final VoidCallback onTap;

  const _HoldingRow({
    super.key,
    required this.feed,
    required this.holding,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final stockName = StocksCatalog.bySymbol[holding.symbol]?.companyName ?? '';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ValueListenableBuilder<StockQuote>(
          valueListenable: feed.quoteListenable(holding.symbol),
          builder: (context, quote, _) {
            final int ltpPaise = quote.ltpPaise;
            final int curValPaise = holding.currentValuePaise(ltpPaise);
            final int pnlPaise = holding.pnlPaise(ltpPaise);
            final bool isGain = pnlPaise >= 0;
            final Color pnlColor = isGain ? AppTheme.gainGreen : AppTheme.lossRed;

            return Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            holding.symbol,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.bgElevated,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '${holding.quantity} qty',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textPrimary,
                                fontFeatures: AppTheme.tabularNumbers,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Avg ${Money.formatPaise(holding.avgCostPaise)} • LTP ${Money.formatPaise(ltpPaise)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                          fontFeatures: AppTheme.tabularNumbers,
                        ),
                      ),
                      if (stockName.isNotEmpty)
                        Text(
                          stockName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Money.formatPaise(curValPaise),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                        fontFeatures: AppTheme.tabularNumbers,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${Money.formatSignedPaise(pnlPaise)} (${Money.formatSignedPercent(pnlPaise, holding.totalInvestedPaise)})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: pnlColor,
                        fontFeatures: AppTheme.tabularNumbers,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
