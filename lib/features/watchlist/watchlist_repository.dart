import 'package:flutter/foundation.dart';

import '../../core/persistence/json_store.dart';
import 'watchlist.dart';

@immutable
class WatchlistSnapshot {
  const WatchlistSnapshot({required this.watchlists, this.selectedId});

  final List<Watchlist> watchlists;
  final String? selectedId;
}

/// Persists watchlists (and which one is selected) as one JSON document, so
/// the list and its contents are always saved atomically together.
class WatchlistRepository {
  WatchlistRepository(this._store);

  static const storageKey = 'watchlists.v1';

  final JsonStore _store;

  /// Returns `null` when nothing has been saved yet *or* the saved data is
  /// unreadable; the caller then seeds defaults.
  WatchlistSnapshot? load() {
    final json = _store.read(storageKey);
    if (json == null) return null;
    try {
      final rawLists = json['watchlists'];
      if (rawLists is! List) throw const FormatException('watchlists');
      final lists = <Watchlist>[];
      for (final raw in rawLists) {
        if (raw is Map<String, dynamic>) {
          lists.add(Watchlist.fromJson(raw));
        }
      }
      final selected = json['selectedId'];
      return WatchlistSnapshot(
        watchlists: lists,
        selectedId: selected is String ? selected : null,
      );
    } on FormatException catch (e) {
      debugPrint('WatchlistRepository: discarding unreadable data ($e)');
      return null;
    }
  }

  Future<void> save(WatchlistSnapshot snapshot) => _store.write(storageKey, {
        'watchlists': [for (final w in snapshot.watchlists) w.toJson()],
        'selectedId': snapshot.selectedId,
      });
}
