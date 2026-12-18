/// Immutable persisted user watchlist containing ordered NSE stock symbols.
class WatchlistModel {
  final String id;
  final String name;
  final List<String> symbols;

  const WatchlistModel({
    required this.id,
    required this.name,
    required this.symbols,
  });

  WatchlistModel copyWith({
    String? name,
    List<String>? symbols,
  }) {
    return WatchlistModel(
      id: id,
      name: name ?? this.name,
      symbols: symbols ?? this.symbols,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'symbols': symbols,
      };

  factory WatchlistModel.fromJson(Map<String, dynamic> json) {
    final rawSymbols = json['symbols'] as List<dynamic>? ?? const [];
    return WatchlistModel(
      id: json['id']?.toString() ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: json['name']?.toString() ?? 'Watchlist',
      symbols: rawSymbols.map((e) => e.toString()).toList(),
    );
  }
}

