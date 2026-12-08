import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/persistence/json_store.dart';
import 'package:trading_app/features/watchlist/watchlist_controller.dart';
import 'package:trading_app/features/watchlist/watchlist_repository.dart';
import 'package:trading_app/market/instrument.dart';

Future<(WatchlistController, JsonStore)> _boot([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final store = JsonStore(prefs);
  final controller = WatchlistController(
    repository: WatchlistRepository(store),
    isKnownSymbol: Instruments.isKnown,
  )..load();
  return (controller, store);
}

/// Simulates an app restart: a brand new controller over the same prefs.
Future<WatchlistController> _restart(JsonStore store) async {
  await store.flush();
  final prefs = await SharedPreferences.getInstance();
  return WatchlistController(
    repository: WatchlistRepository(JsonStore(prefs)),
    isKnownSymbol: Instruments.isKnown,
  )..load();
}

void main() {
  test('seeds a default watchlist on first launch', () async {
    final (c, _) = await _boot();
    expect(c.watchlists, hasLength(1));
    expect(c.selected!.symbols, WatchlistController.defaultSymbols);
  });

  test('create, rename and delete persist across restarts', () async {
    final (c, store) = await _boot();
    final banks = c.create('Banks');
    c.addSymbol(banks.id, 'SBIN');
    c.addSymbol(banks.id, 'AXISBANK');
    c.rename(banks.id, 'PSU & Pvt Banks');

    final first = c.watchlists.first.id;
    c.delete(first);

    final restored = await _restart(store);
    expect(restored.watchlists.map((w) => w.name), ['PSU & Pvt Banks']);
    expect(restored.selected!.symbols, ['SBIN', 'AXISBANK']);
  });

  test('validates names', () async {
    final (c, _) = await _boot();
    expect(c.validateName('   '), isNotNull);
    expect(c.validateName('my watchlist'), contains('already exists'));
    expect(c.validateName('x' * 25), isNotNull);
    expect(c.validateName('Tech'), isNull);
    expect(() => c.create(''), throwsArgumentError);
  });

  test('reorder uses ReorderableListView index semantics and persists',
      () async {
    final (c, store) = await _boot();
    final id = c.selected!.id;
    // [RELIANCE, TCS, HDFCBANK, INFY, ICICIBANK] → drag RELIANCE below INFY
    c.reorder(id, 0, 4);
    expect(c.selected!.symbols,
        ['TCS', 'HDFCBANK', 'INFY', 'RELIANCE', 'ICICIBANK']);
    c.reorder(id, 4, 0);
    expect(c.selected!.symbols,
        ['ICICIBANK', 'TCS', 'HDFCBANK', 'INFY', 'RELIANCE']);

    final restored = await _restart(store);
    expect(restored.selected!.symbols,
        ['ICICIBANK', 'TCS', 'HDFCBANK', 'INFY', 'RELIANCE']);
  });

  test('remove is persisted and can be undone', () async {
    final (c, store) = await _boot();
    final id = c.selected!.id;
    final index = c.removeSymbol(id, 'HDFCBANK');
    expect(index, 2);
    expect(c.selected!.contains('HDFCBANK'), isFalse);

    var restored = await _restart(store);
    expect(restored.selected!.contains('HDFCBANK'), isFalse);

    c.insertSymbol(id, 'HDFCBANK', index);
    expect(c.selected!.symbols[2], 'HDFCBANK');
    restored = await _restart(store);
    expect(restored.selected!.symbols[2], 'HDFCBANK');
  });

  test('does not add duplicates or unknown symbols', () async {
    final (c, _) = await _boot();
    final id = c.selected!.id;
    c.addSymbol(id, 'TCS');
    expect(c.selected!.symbols.where((s) => s == 'TCS'), hasLength(1));
    expect(() => c.addSymbol(id, 'DOGE'), throwsArgumentError);
  });

  test('sanitises unknown/duplicate symbols from storage', () async {
    final (c, _) = await _boot({
      WatchlistRepository.storageKey:
          '{"watchlists":[{"id":"a","name":"A","symbols":["TCS","FOO","TCS",7,"ITC"]}],"selectedId":"a"}',
    });
    expect(c.selected!.symbols, ['TCS', 'ITC']);
  });

  test('falls back to defaults when stored data is corrupt', () async {
    final (c, _) = await _boot({WatchlistRepository.storageKey: '{not json'});
    expect(c.watchlists, hasLength(1));
    expect(c.selected!.name, 'My Watchlist');
  });

  test('deleting the last watchlist leaves an empty state', () async {
    final (c, _) = await _boot();
    c.delete(c.selected!.id);
    expect(c.watchlists, isEmpty);
    expect(c.selected, isNull);
  });
}
