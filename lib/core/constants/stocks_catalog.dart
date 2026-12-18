/// Metadata and baseline opening price for a supported equity symbol.
class StockInfo {
  final String symbol;
  final String companyName;
  final String sector;
  final int basePricePaise;

  const StockInfo({
    required this.symbol,
    required this.companyName,
    required this.sector,
    required this.basePricePaise,
  });
}

/// Fixed catalog of the 10 NSE stocks used consistently across the entire app.
abstract final class StocksCatalog {
  static const int initialWalletBalancePaise = 50000000; // ₹5,00,000.00

  static const List<StockInfo> all = [
    StockInfo(
      symbol: 'RELIANCE',
      companyName: 'Reliance Industries Ltd.',
      sector: 'Energy',
      basePricePaise: 294550, // ₹2,945.50
    ),
    StockInfo(
      symbol: 'TCS',
      companyName: 'Tata Consultancy Services Ltd.',
      sector: 'IT',
      basePricePaise: 398240, // ₹3,982.40
    ),
    StockInfo(
      symbol: 'INFY',
      companyName: 'Infosys Ltd.',
      sector: 'IT',
      basePricePaise: 184525, // ₹1,845.25
    ),
    StockInfo(
      symbol: 'HDFCBANK',
      companyName: 'HDFC Bank Ltd.',
      sector: 'Banking',
      basePricePaise: 172480, // ₹1,724.80
    ),
    StockInfo(
      symbol: 'ICICIBANK',
      companyName: 'ICICI Bank Ltd.',
      sector: 'Banking',
      basePricePaise: 129860, // ₹1,298.60
    ),
    StockInfo(
      symbol: 'SBIN',
      companyName: 'State Bank of India',
      sector: 'Banking',
      basePricePaise: 84235, // ₹842.35
    ),
    StockInfo(
      symbol: 'ITC',
      companyName: 'ITC Ltd.',
      sector: 'FMCG',
      basePricePaise: 47890, // ₹478.90
    ),
    StockInfo(
      symbol: 'LT',
      companyName: 'Larsen & Toubro Ltd.',
      sector: 'Infra',
      basePricePaise: 361500, // ₹3,615.00
    ),
    StockInfo(
      symbol: 'BHARTIARTL',
      companyName: 'Bharti Airtel Ltd.',
      sector: 'Telecom',
      basePricePaise: 162275, // ₹1,622.75
    ),
    StockInfo(
      symbol: 'AXISBANK',
      companyName: 'Axis Bank Ltd.',
      sector: 'Banking',
      basePricePaise: 115620, // ₹1,156.20
    ),
  ];

  static final Map<String, StockInfo> bySymbol = {
    for (final stock in all) stock.symbol: stock,
  };

  static List<String> get symbols => all.map((s) => s.symbol).toList(growable: false);
}

