import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'watchlist.dart';
import 'watchlist_repository.dart';

/// Owns the user's watchlists. Every mutation notifies listeners and is
/// persisted immediately.
///
/// Note this controller knows nothing about prices: rows bind to the
/// `PriceStore` by symbol, so structural edits (reorder/remove) can never
/// leave a row showing another symbol's ticks.
class WatchlistController extends ChangeNotifier {
  WatchlistController({
    required WatchlistRepository repository,
    required bool Function(String symbol) isKnownSymbol,
    math.Random? random,
  })  : _repository = repository,
        _isKnownSymbol = isKnownSymbol,
        _random = random ?? math.Random();

  static const int maxWatchlists = 10;
  static const int maxNameLength = 24;

  /// What a first-time user sees.
  static const List<String> defaultSymbols = [
    'RELIANCE', 'TCS', 'HDFCBANK', 'INFY', 'ICICIBANK', //
  ];

  final WatchlistRepository _repository;
  final bool Function(String symbol) _isKnownSymbol;
  final math.Random _random;

  List<Watchlist> _watchlists = const [];
  String? _selectedId;

  List<Watchlist> get watchlists => _watchlists;

  Watchlist? get selected {
    for (final w in _watchlists) {
      if (w.id == _selectedId) return w;
    }
    return _watchlists.isEmpty ? null : _watchlists.first;
  }

  bool get canCreate => _watchlists.length < maxWatchlists;

  Watchlist? byId(String id) {
    for (final w in _watchlists) {
      if (w.id == id) return w;
    }
    return null;
  }

  /// Restores saved state, sanitising anything unexpected (unknown or
  /// duplicate symbols, duplicate ids, blank names). Seeds a default
  /// watchlist on first launch.
  void load() {
    final snapshot = _repository.load();
    if (snapshot == null) {
      _watchlists = [
        Watchlist(id: _newId(), name: 'My Watchlist', symbols: defaultSymbols),
      ];
      _selectedId = _watchlists.first.id;
      _commit();
      return;
    }

    final seenIds = <String>{};
    final restored = <Watchlist>[];
    for (final w in snapshot.watchlists) {
      if (!seenIds.add(w.id)) continue;
      final seenSymbols = <String>{};
      final symbols = [
        for (final s in w.symbols)
          if (_isKnownSymbol(s) && seenSymbols.add(s)) s,
      ];
      final name = w.name.trim().isEmpty ? 'Watchlist' : w.name.trim();
      restored.add(w.copyWith(name: name, symbols: symbols));
    }
    _watchlists = List.unmodifiable(restored.take(maxWatchlists));
    _selectedId = snapshot.selectedId;
    notifyListeners();
  }

  void select(String id) {
    if (byId(id) == null || id == _selectedId) return;
    _selectedId = id;
    _commit();
  }

  /// Returns a user-facing error, or `null` if [name] is acceptable.
  String? validateName(String name, {String? excludingId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Name cannot be empty';
    if (trimmed.length > maxNameLength) {
      return 'Name must be at most $maxNameLength characters';
    }
    final duplicate = _watchlists.any(
      (w) => w.id != excludingId && w.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (duplicate) return 'A watchlist named "$trimmed" already exists';
    return null;
  }

  Watchlist create(String name) {
    if (!canCreate) {
      throw StateError('You can have at most $maxWatchlists watchlists');
    }
    final error = validateName(name);
    if (error != null) throw ArgumentError.value(name, 'name', error);
    final watchlist =
        Watchlist(id: _newId(), name: name.trim(), symbols: const []);
    _watchlists = List.unmodifiable([..._watchlists, watchlist]);
    _selectedId = watchlist.id;
    _commit();
    return watchlist;
  }

  void rename(String id, String name) {
    final error = validateName(name, excludingId: id);
    if (error != null) throw ArgumentError.value(name, 'name', error);
    _update(id, (w) => w.copyWith(name: name.trim()));
  }

  void delete(String id) {
    final index = _watchlists.indexWhere((w) => w.id == id);
    if (index < 0) return;
    final next = [..._watchlists]..removeAt(index);
    _watchlists = List.unmodifiable(next);
    if (_selectedId == id) {
      _selectedId =
          next.isEmpty ? null : next[math.min(index, next.length - 1)].id;
    }
    _commit();
  }

  void addSymbol(String id, String symbol) {
    if (!_isKnownSymbol(symbol)) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown instrument');
    }
    _update(id, (w) => w.contains(symbol) ? w : w.copyWith(symbols: [...w.symbols, symbol]));
  }

  /// Removes [symbol] and returns its former index (for undo), or -1.
  int removeSymbol(String id, String symbol) {
    final watchlist = byId(id);
    final index = watchlist?.symbols.indexOf(symbol) ?? -1;
    if (index < 0) return -1;
    _update(id, (w) => w.copyWith(symbols: [...w.symbols]..removeAt(index)));
    return index;
  }

  /// Re-inserts a removed symbol (undo). No-op if it's already present or
  /// the watchlist no longer exists.
  void insertSymbol(String id, String symbol, int index) {
    final watchlist = byId(id);
    if (watchlist == null || watchlist.contains(symbol) || !_isKnownSymbol(symbol)) {
      return;
    }
    final at = index.clamp(0, watchlist.symbols.length).toInt();
    _update(id, (w) => w.copyWith(symbols: [...w.symbols]..insert(at, symbol)));
  }

  /// Moves the item at [oldIndex] to [newIndex], using the index semantics of
  /// `ReorderableListView.onReorder` (where [newIndex] is computed *before*
  /// the item is removed).
  void reorder(String id, int oldIndex, int newIndex) {
    final watchlist = byId(id);
    if (watchlist == null) return;
    final length = watchlist.symbols.length;
    if (oldIndex < 0 || oldIndex >= length) return;
    var target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    target = target.clamp(0, length - 1).toInt();
    if (target == oldIndex) return;
    final symbols = [...watchlist.symbols];
    final moved = symbols.removeAt(oldIndex);
    symbols.insert(target, moved);
    _update(id, (w) => w.copyWith(symbols: symbols));
  }

  void _update(String id, Watchlist Function(Watchlist) change) {
    final index = _watchlists.indexWhere((w) => w.id == id);
    if (index < 0) return;
    final current = _watchlists[index];
    final updated = change(current);
    if (identical(updated, current)) return;
    _watchlists = List.unmodifiable([..._watchlists]..[index] = updated);
    _commit();
  }

  void _commit() {
    notifyListeners();
    unawaited(_repository.save(
      WatchlistSnapshot(watchlists: _watchlists, selectedId: selected?.id),
    ));
  }

  String _newId() =>
      'wl_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${_random.nextInt(1 << 20).toRadixString(36)}';
}
