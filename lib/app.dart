import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trading_app/core/constants/stocks_catalog.dart';
import 'package:trading_app/core/storage/local_storage_service.dart';
import 'package:trading_app/core/theme/app_theme.dart';
import 'package:trading_app/core/utils/money.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_cubit.dart';
import 'package:trading_app/features/holdings/bloc/portfolio_state.dart';
import 'package:trading_app/features/holdings/presentation/holdings_screen.dart';
import 'package:trading_app/features/market/data/market_feed_service.dart';
import 'package:trading_app/features/market/presentation/market_screen.dart';
import 'package:trading_app/features/trade/models/trade_order.dart';
import 'package:trading_app/features/trade/presentation/buy_sell_screen.dart';
import 'package:trading_app/features/trade/presentation/order_history_screen.dart';
import 'package:trading_app/features/watchlist/bloc/watchlist_cubit.dart';
import 'package:trading_app/features/watchlist/presentation/watchlist_screen.dart';

/// Root trading application wiring single-source-of-truth [MarketFeedService],
/// [WatchlistCubit], and [PortfolioCubit] across the 4 trading surfaces.
class TradingApp extends StatefulWidget {
  final LocalStorageService storage;
  final MarketFeedService? marketFeed;

  const TradingApp({
    super.key,
    required this.storage,
    this.marketFeed,
  });

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  late final MarketFeedService _feed;
  late final bool _ownsFeed;

  @override
  void initState() {
    super.initState();
    _ownsFeed = widget.marketFeed == null;
    _feed = widget.marketFeed ?? MarketFeedService(initialTicksPerSecPerStock: 1);
  }

  @override
  void dispose() {
    if (_ownsFeed) {
      _feed.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => WatchlistCubit(widget.storage)),
        BlocProvider(
          create: (_) => PortfolioCubit(storage: widget.storage, feed: _feed),
        ),
      ],
      child: MaterialApp(
        title: '021 Trading Desk',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme(),
        home: _HomeShell(feed: _feed),
      ),
    );
  }
}

class _HomeShell extends StatefulWidget {
  final MarketFeedService feed;

  const _HomeShell({required this.feed});

  @override
  State<_HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<_HomeShell> {
  int _tabIndex = 0;
  final String _selectedTradeSymbol = StocksCatalog.all.first.symbol;

  void _openBuySellScreen(
    BuildContext context,
    String symbol, {
    OrderSide side = OrderSide.buy,
  }) {
    final portfolioCubit = context.read<PortfolioCubit>();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: portfolioCubit,
          child: BuySellScreen(
            feed: widget.feed,
            initialSymbol: symbol,
            initialSide: side,
            onNavigateToHoldings: () {
              if (mounted) setState(() => _tabIndex = 3);
            },
          ),
        ),
      ),
    );
  }

  Future<void> _confirmResetDemo(BuildContext context) async {
    final cubit = context.read<PortfolioCubit>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        backgroundColor: AppTheme.bgCard,
        title: const Text('Reset Portfolio?'),
        content: const Text(
          'This resets cash balance to ₹5,00,000.00 and clears all holdings and orders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.lossRed),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      cubit.resetDemoAccount();
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Watchlists', 'Live Market', 'Buy / Sell', 'Holdings'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[_tabIndex],
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
        actions: [
          BlocBuilder<PortfolioCubit, PortfolioState>(
            buildWhen: (prev, cur) =>
                prev.walletBalancePaise != cur.walletBalancePaise,
            builder: (context, state) {
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 10),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.bgElevated,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.borderSubtle),
                ),
                alignment: Alignment.center,
                child: Text(
                  Money.formatPaise(state.walletBalancePaise),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                    fontFeatures: AppTheme.tabularNumbers,
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Order History',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () {
              final portfolioCubit = context.read<PortfolioCubit>();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BlocProvider.value(
                    value: portfolioCubit,
                    child: const OrderHistoryScreen(),
                  ),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            color: AppTheme.bgElevated,
            onSelected: (value) {
              if (value == 'reset') {
                _confirmResetDemo(context);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'reset',
                child: Text('Reset Demo Balance & Orders'),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          WatchlistScreen(
            feed: widget.feed,
            onTradeStock: (symbol) => _openBuySellScreen(context, symbol),
          ),
          MarketScreen(
            feed: widget.feed,
            onTradeStock: (symbol) => _openBuySellScreen(context, symbol),
          ),
          BuySellTicketView(
            feed: widget.feed,
            initialSymbol: _selectedTradeSymbol,
            onNavigateToHoldings: () => setState(() => _tabIndex = 3),
          ),
          HoldingsScreen(
            feed: widget.feed,
            onTradeStock: (symbol) => _openBuySellScreen(context, symbol),
            onExploreMarket: () => setState(() => _tabIndex = 1),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.bookmark_outline),
            selectedIcon: Icon(Icons.bookmark_rounded),
            label: 'Watchlist',
          ),
          NavigationDestination(
            icon: Icon(Icons.show_chart_rounded),
            selectedIcon: Icon(Icons.show_chart_rounded),
            label: 'Market',
          ),
          NavigationDestination(
            icon: Icon(Icons.swap_horiz_rounded),
            selectedIcon: Icon(Icons.swap_horiz_rounded),
            label: 'Trade',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'Holdings',
          ),
        ],
      ),
    );
  }
}
