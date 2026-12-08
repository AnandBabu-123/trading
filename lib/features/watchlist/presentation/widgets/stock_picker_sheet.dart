import 'package:flutter/material.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';

/// Multi-select bottom sheet showing all 10 available stocks to add/remove
/// from the currently active watchlist while preserving relative order.
class StockPickerSheet extends StatefulWidget {
  final String watchlistName;
  final List<String> initialSymbols;
  final MarketFeedService feed;

  const StockPickerSheet({
    super.key,
    required this.watchlistName,
    required this.initialSymbols,
    required this.feed,
  });

  static Future<List<String>?> show(
    BuildContext context, {
    required String watchlistName,
    required List<String> initialSymbols,
    required MarketFeedService feed,
  }) {
    return showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StockPickerSheet(
        watchlistName: watchlistName,
        initialSymbols: initialSymbols,
        feed: feed,
      ),
    );
  }

  @override
  State<StockPickerSheet> createState() => _StockPickerSheetState();
}

class _StockPickerSheetState extends State<StockPickerSheet> {
  late final List<String> _orderedSelection;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _orderedSelection = [...widget.initialSymbols];
  }

  @override
  Widget build(BuildContext context) {
    final q = _search.trim().toLowerCase();
    final stocks = StocksCatalog.all.where((s) {
      if (q.isEmpty) return true;
      return s.symbol.toLowerCase().contains(q) ||
          s.companyName.toLowerCase().contains(q);
    }).toList();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.78,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppTheme.borderSubtle,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Edit Stocks • ${widget.watchlistName}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_orderedSelection.length} of ${StocksCatalog.all.length} stocks selected',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'Search symbol or company...',
                prefixIcon: Icon(Icons.search, size: 19),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(),
          Expanded(
            child: ListView.separated(
              itemCount: stocks.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final stock = stocks[index];
                final isSelected = _orderedSelection.contains(stock.symbol);
                final quote = widget.feed.currentQuote(stock.symbol);

                return CheckboxListTile(
                  value: isSelected,
                  activeColor: AppTheme.accentBlue,
                  title: Row(
                    children: [
                      Text(
                        stock.symbol,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        Money.formatPaise(quote.ltpPaise),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                          fontFeatures: AppTheme.tabularNumbers,
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(
                    stock.companyName,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textMuted,
                    ),
                  ),
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        if (!_orderedSelection.contains(stock.symbol)) {
                          _orderedSelection.add(stock.symbol);
                        }
                      } else {
                        _orderedSelection.remove(stock.symbol);
                      }
                    });
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accentBlue,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, _orderedSelection),
                  child: const Text(
                    'Save Watchlist Stocks',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
