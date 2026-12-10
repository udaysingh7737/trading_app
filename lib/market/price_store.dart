import 'dart:async';

import 'package:flutter/foundation.dart';

import 'instrument.dart';
import 'market_feed.dart';
import 'quote.dart';

/// The single source of truth for prices in the app.
///
/// Subscribes to the [MarketFeed] once, for the lifetime of the app, and
/// keeps one [ValueNotifier] per symbol. Widgets subscribe to *just the
/// symbol they render*, which gives us:
///
/// * **Targeted rebuilds** – a tick for TCS only notifies TCS listeners.
/// * **Consistency** – two watchlists showing INFY share the same notifier,
///   so they can never disagree.
/// * **Correct bindings** – rows look up their notifier by symbol, so after a
///   reorder a row can't display another symbol's ticks.
/// * **Freshness** – the store keeps updating while screens are off-stage;
///   returning to a screen always shows the current price.
/// * **Frame coalescing** – many ticks within one frame just mark a widget
///   dirty repeatedly; Flutter rebuilds it once per frame.
class PriceStore {
  PriceStore({
    required MarketFeed feed,
    List<Instrument> instruments = Instruments.all,
  }) {
    for (final instrument in instruments) {
      _quotes[instrument.symbol] = ValueNotifier(Quote.initial(instrument));
    }
    _subscription = feed.ticks.listen(
      _onTicks,
      onError: (Object error, StackTrace stack) {
        // A bad batch must never take the whole price pipeline down.
        _lastError.value = error;
        debugPrint('PriceStore: feed error: $error');
      },
    );
  }

  final Map<String, ValueNotifier<Quote>> _quotes = {};
  final ValueNotifier<Object?> _lastError = ValueNotifier(null);
  late final StreamSubscription<List<PriceTick>> _subscription;

  int _totalTicks = 0;
  int _rejectedTicks = 0;

  /// Total ticks applied since start. Sampled by the throughput meter.
  int get totalTicks => _totalTicks;

  /// Ticks dropped because they were malformed (unknown symbol, bad price).
  int get rejectedTicks => _rejectedTicks;

  ValueListenable<Object?> get lastError => _lastError;

  Iterable<String> get symbols => _quotes.keys;

  bool isKnown(String symbol) => _quotes.containsKey(symbol);

  /// Live quote for [symbol]. Throws [ArgumentError] for unknown symbols.
  ValueListenable<Quote> watch(String symbol) {
    final notifier = _quotes[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown instrument');
    }
    return notifier;
  }

  /// Snapshot of the current quote for [symbol].
  Quote quoteOf(String symbol) => watch(symbol).value;

  /// Seeds a real initial market snapshot (e.g. from historical/quote API)
  /// without incrementing the live tick throughput counter.
  void seedQuote(Quote quote) {
    final notifier = _quotes[quote.symbol];
    if (notifier == null) return;
    notifier.value = quote;
  }

  /// A listenable that fires when any of [symbols] ticks.
  Listenable watchAll(Iterable<String> symbols) =>
      Listenable.merge([for (final s in symbols) watch(s)]);

  void _onTicks(List<PriceTick> batch) {
    for (final tick in batch) {
      final notifier = _quotes[tick.symbol];
      if (notifier == null || !tick.price.isPositive) {
        _rejectedTicks++;
        continue;
      }
      notifier.value = notifier.value.applyTick(tick);
      _totalTicks++;
    }
  }

  void dispose() {
    _subscription.cancel();
    for (final notifier in _quotes.values) {
      notifier.dispose();
    }
    _lastError.dispose();
  }
}
