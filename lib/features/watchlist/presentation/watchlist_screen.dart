import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/market/presentation/widgets/live_price_cell.dart';
import 'package:trading_app/features/watchlist/bloc/watchlist_cubit.dart';
import 'package:trading_app/features/watchlist/bloc/watchlist_state.dart';
import 'package:trading_app/features/watchlist/models/watchlist_model.dart';
import 'package:trading_app/features/watchlist/presentation/widgets/stock_picker_sheet.dart';

/// Feature 1: Multi-watchlist view with create/rename/delete, stock picker,
/// drag reordering, stock removal, empty states, and tap-to-trade.
class WatchlistScreen extends StatelessWidget {
  final MarketFeedService feed;
  final void Function(String symbol) onTradeStock;

  const WatchlistScreen({
    super.key,
    required this.feed,
    required this.onTradeStock,
  });

  Future<void> _showNameDialog(
    BuildContext context, {
    required String title,
    required String confirmLabel,
    String initialValue = '',
    required void Function(String name) onConfirm,
  }) async {
    final controller = TextEditingController(text: initialValue);
    String? errorText;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (dialogCtx, setState) {
          return AlertDialog(
            backgroundColor: AppTheme.bgCard,
            title: Text(title, style: const TextStyle(fontSize: 17)),
            content: TextField(
              controller: controller,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'e.g. Banking Leaders',
                errorText: errorText,
              ),
              onSubmitted: (_) {
                final val = controller.text.trim();
                if (val.isEmpty) {
                  setState(() => errorText = 'Please enter a name');
                  return;
                }
                onConfirm(val);
                Navigator.pop(dialogCtx);
              },
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.accentBlue,
                ),
                onPressed: () {
                  final val = controller.text.trim();
                  if (val.isEmpty) {
                    setState(() => errorText = 'Please enter a name');
                    return;
                  }
                  onConfirm(val);
                  Navigator.pop(dialogCtx);
                },
                child: Text(confirmLabel),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _confirmDeleteWatchlist(
    BuildContext context,
    WatchlistModel watchlist,
  ) async {
    final cubit = context.read<WatchlistCubit>();
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        title: const Text('Delete Watchlist'),
        content: Text('Delete "${watchlist.name}"? This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.lossRed),
            onPressed: () {
              cubit.deleteWatchlist(watchlist.id);
              Navigator.pop(dialogCtx);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  Future<void> _openStockPicker(
    BuildContext context,
    WatchlistModel watchlist,
  ) async {
    final cubit = context.read<WatchlistCubit>();
    final updated = await StockPickerSheet.show(
      context,
      watchlistName: watchlist.name,
      initialSymbols: watchlist.symbols,
      feed: feed,
    );
    if (updated != null) {
      cubit.setStocksForWatchlist(watchlist.id, updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WatchlistCubit, WatchlistState>(
      builder: (context, state) {
        final cubit = context.read<WatchlistCubit>();
        final active = state.activeWatchlist;

        if (state.watchlists.isEmpty || active == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.bookmark_border_rounded,
                    size: 52,
                    color: AppTheme.textMuted,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No watchlists yet',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Create a watchlist to track live NSE quotes.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.accentBlue,
                    ),
                    onPressed: () => _showNameDialog(
                      context,
                      title: 'Create Watchlist',
                      confirmLabel: 'Create',
                      onConfirm: cubit.createWatchlist,
                    ),
                    icon: const Icon(Icons.add),
                    label: const Text('Create Watchlist'),
                  ),
                ],
              ),
            ),
          );
        }

        return Column(
          children: [
            _buildWatchlistTabsBar(context, state, active),
            _buildToolbar(context, active),
            const Divider(),
            Expanded(
              child: active.symbols.isEmpty
                  ? _buildEmptyWatchlistState(context, active)
                  : ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      itemCount: active.symbols.length,
                      onReorder: (oldIdx, newIdx) =>
                          cubit.reorderStocks(active.id, oldIdx, newIdx),
                      itemBuilder: (context, index) {
                        final symbol = active.symbols[index];
                        final info = StocksCatalog.bySymbol[symbol];

                        return Container(
                          key: ValueKey('${active.id}_$symbol'),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(color: AppTheme.borderSubtle),
                            ),
                          ),
                          child: InkWell(
                            onTap: () => onTradeStock(symbol),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  ReorderableDragStartListener(
                                    index: index,
                                    child: const Padding(
                                      padding: EdgeInsets.only(
                                        right: 10,
                                        left: 4,
                                        top: 4,
                                        bottom: 4,
                                      ),
                                      child: Icon(
                                        Icons.drag_indicator_rounded,
                                        size: 20,
                                        color: AppTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          symbol,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                        if (info != null)
                                          Text(
                                            info.companyName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.textMuted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  LivePriceCell(
                                    key: ValueKey(
                                      'wl_cell_${active.id}_$symbol',
                                    ),
                                    quoteListenable:
                                        feed.quoteListenable(symbol),
                                  ),
                                  IconButton(
                                    tooltip: 'Remove from watchlist',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppTheme.textMuted,
                                    ),
                                    onPressed: () =>
                                        cubit.removeStock(active.id, symbol),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildWatchlistTabsBar(
    BuildContext context,
    WatchlistState state,
    WatchlistModel active,
  ) {
    final cubit = context.read<WatchlistCubit>();
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.watchlists.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, index) {
                final wl = state.watchlists[index];
                final isSelected = wl.id == active.id;
                return ChoiceChip(
                  label: Text(
                    '${wl.name} (${wl.symbols.length})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected ? Colors.white : AppTheme.textMuted,
                    ),
                  ),
                  selected: isSelected,
                  selectedColor: AppTheme.accentBlue,
                  backgroundColor: AppTheme.bgCard,
                  side: BorderSide(
                    color: isSelected
                        ? AppTheme.accentBlue
                        : AppTheme.borderSubtle,
                  ),
                  onSelected: (_) => cubit.selectWatchlist(wl.id),
                );
              },
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(
            tooltip: 'New Watchlist',
            style: IconButton.styleFrom(
              backgroundColor: AppTheme.bgElevated,
              foregroundColor: AppTheme.accentBlue,
            ),
            onPressed: () => _showNameDialog(
              context,
              title: 'Create Watchlist',
              confirmLabel: 'Create',
              onConfirm: cubit.createWatchlist,
            ),
            icon: const Icon(Icons.add_rounded, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, WatchlistModel active) {
    final cubit = context.read<WatchlistCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Hold drag handle to reorder • Tap row to trade',
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton.icon(
            onPressed: () => _openStockPicker(context, active),
            icon: const Icon(Icons.playlist_add_rounded, size: 18),
            label: const Text('Add Stocks', style: TextStyle(fontSize: 12)),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, size: 20),
            color: AppTheme.bgElevated,
            onSelected: (value) {
              if (value == 'rename') {
                _showNameDialog(
                  context,
                  title: 'Rename Watchlist',
                  confirmLabel: 'Rename',
                  initialValue: active.name,
                  onConfirm: (newName) =>
                      cubit.renameWatchlist(active.id, newName),
                );
              } else if (value == 'delete') {
                _confirmDeleteWatchlist(context, active);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(Icons.edit_outlined, size: 18),
                    SizedBox(width: 8),
                    Text('Rename Watchlist'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete_outline,
                        size: 18, color: AppTheme.lossRed),
                    SizedBox(width: 8),
                    Text('Delete Watchlist',
                        style: TextStyle(color: AppTheme.lossRed)),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyWatchlistState(
    BuildContext context,
    WatchlistModel active,
  ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.candlestick_chart_outlined,
              size: 48,
              color: AppTheme.textMuted,
            ),
            const SizedBox(height: 12),
            Text(
              '"${active.name}" is empty',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add any of the 10 tracked NSE stocks to monitor live prices.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style:
                  FilledButton.styleFrom(backgroundColor: AppTheme.accentBlue),
              onPressed: () => _openStockPicker(context, active),
              icon: const Icon(Icons.add),
              label: const Text('Add Stocks'),
            ),
          ],
        ),
      ),
    );
  }
}
