import 'package:flutter/foundation.dart';

/// A named, ordered list of symbols.
@immutable
class Watchlist {
  Watchlist({
    required this.id,
    required this.name,
    required List<String> symbols,
  }) : symbols = List.unmodifiable(symbols);

  final String id;
  final String name;
  final List<String> symbols;

  bool get isEmpty => symbols.isEmpty;

  bool contains(String symbol) => symbols.contains(symbol);

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
        id: id,
        name: name ?? this.name,
        symbols: symbols ?? this.symbols,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'symbols': symbols,
      };

  /// Throws [FormatException] if the JSON doesn't have the expected shape.
  factory Watchlist.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final symbols = json['symbols'];
    if (id is! String || name is! String || symbols is! List) {
      throw FormatException('Malformed watchlist', json);
    }
    return Watchlist(
      id: id,
      name: name,
      symbols: [for (final s in symbols) if (s is String) s],
    );
  }
}
