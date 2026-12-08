import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small JSON document store on top of [SharedPreferences].
///
/// * Reads are synchronous (prefs are loaded once at startup).
/// * Corrupt or unexpected data never crashes the app: it is logged and
///   treated as missing, so callers fall back to defaults.
/// * Writes are serialised through a queue so they land in the order they
///   were issued, even though the platform channel is async. The JSON is
///   encoded *before* queueing, capturing the state at the time of the call.
class JsonStore {
  JsonStore(this._prefs);

  final SharedPreferences _prefs;
  Future<void> _pending = Future<void>.value();

  Map<String, dynamic>? read(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      debugPrint('JsonStore: "$key" is not a JSON object; ignoring');
    } on FormatException catch (e) {
      debugPrint('JsonStore: "$key" is corrupt ($e); ignoring');
    }
    return null;
  }

  Future<void> write(String key, Map<String, dynamic> document) {
    final encoded = jsonEncode(document);
    _pending = _pending.then((_) async {
      try {
        final ok = await _prefs.setString(key, encoded);
        if (!ok) debugPrint('JsonStore: failed to persist "$key"');
      } catch (e) {
        debugPrint('JsonStore: error persisting "$key": $e');
      }
    });
    return _pending;
  }

  /// Completes when all queued writes have finished.
  Future<void> flush() => _pending;
}
