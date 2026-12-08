import 'package:flutter/material.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/market/presentation/widgets/live_price_cell.dart';
import 'package:trading_app/features/market/presentation/widgets/tick_rate_bar.dart';

/// Feature 2: Continuously updating Market Overview across all 10 stocks.
class MarketScreen extends StatefulWidget {
  final MarketFeedService feed;
  final void Function(String symbol) onTradeStock;

  const MarketScreen({
    super.key,
    required this.feed,
    required this.onTradeStock,
  });

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lower = _query.trim().toLowerCase();
    final filteredStocks = StocksCatalog.all.where((stock) {
      if (lower.isEmpty) return true;
      return stock.symbol.toLowerCase().contains(lower) ||
          stock.companyName.toLowerCase().contains(lower) ||
          stock.sector.toLowerCase().contains(lower);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              TickRateBar(feed: widget.feed),
              const SizedBox(height: 10),
              TextField(
                controller: _searchController,
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Filter 10 NSE stocks (e.g. RELIANCE, Banking)...',
                  hintStyle:
                      const TextStyle(fontSize: 13, color: AppTheme.textMuted),
                  prefixIcon: const Icon(Icons.search, size: 19),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  isDense: true,
                ),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'INSTRUMENT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: AppTheme.textMuted,
                  ),
                ),
              ),
              Text(
                'LTP / DAY CHG',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.6,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
        ),
        const Divider(),
        Expanded(
          child: filteredStocks.isEmpty
              ? const Center(
                  child: Text(
                    'No stocks matched your filter.',
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                )
              : ListView.separated(
                  itemCount: filteredStocks.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final stock = filteredStocks[index];
                    return InkWell(
                      key: ValueKey('market_${stock.symbol}'),
                      onTap: () => widget.onTradeStock(stock.symbol),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        stock.symbol,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppTheme.bgElevated,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          stock.sector,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: AppTheme.textMuted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    stock.companyName,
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
                            const SizedBox(width: 12),
                            LivePriceCell(
                              key: ValueKey('market_cell_${stock.symbol}'),
                              quoteListenable:
                                  widget.feed.quoteListenable(stock.symbol),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
