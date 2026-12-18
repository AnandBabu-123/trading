import 'package:trading_app/features/holdings/models/holding_model.dart';
import 'package:trading_app/features/trade/models/trade_order.dart';

enum HoldingsSortField { pnl, symbol, currentValue }

class PortfolioState {
  final int walletBalancePaise;
  final List<HoldingModel> holdings;
  final List<TradeOrder> orders;
  final HoldingsSortField sortField;
  final bool sortAscending;

  const PortfolioState({
    required this.walletBalancePaise,
    required this.holdings,
    required this.orders,
    this.sortField = HoldingsSortField.pnl,
    this.sortAscending = false,
  });

  HoldingModel? holdingFor(String symbol) {
    for (final h in holdings) {
      if (h.symbol == symbol) return h;
    }
    return null;
  }

  PortfolioState copyWith({
    int? walletBalancePaise,
    List<HoldingModel>? holdings,
    List<TradeOrder>? orders,
    HoldingsSortField? sortField,
    bool? sortAscending,
  }) {
    return PortfolioState(
      walletBalancePaise: walletBalancePaise ?? this.walletBalancePaise,
      holdings: holdings ?? this.holdings,
      orders: orders ?? this.orders,
      sortField: sortField ?? this.sortField,
      sortAscending: sortAscending ?? this.sortAscending,
    );
  }
}

