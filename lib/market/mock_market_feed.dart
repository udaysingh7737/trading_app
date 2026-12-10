import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/money/money.dart';
import 'instrument.dart';
import 'market_feed.dart';
import 'quote.dart';

/// Tunables for the simulated market.
abstract final class FeedConfig {
  /// Default ticks/second per symbol. Override at build time with
  /// `--dart-define=TICK_RATE=10`, or at runtime from the Markets screen.
  static double get defaultTicksPerSecondPerSymbol =>
      double.tryParse(const String.fromEnvironment('TICK_RATE')) ?? 2;

  /// Presets offered in the in-app debug sheet. 20/s × 10 stocks = 200 ticks/s.
  static const List<double> presets = [0.5, 1, 2, 5, 10, 20];

  static const double maxTicksPerSecondPerSymbol = 100;

  /// Price-moving volatility per second, as a fraction of price.
  /// Deliberately higher than a real market so the demo is lively.
  static const double volatilityPerSecond = 0.0006;

  /// Gentle pull back towards the previous close so prices stay plausible
  /// during long sessions.
  static const double meanReversionPerSecond = 0.002;

  /// Prices are clamped to ±10% of the previous close (exchange circuit band).
  static const int circuitBandPercent = 10;
}

/// A random-walk market simulator.
///
/// Design:
/// * One heartbeat timer (~60 Hz) regardless of the configured rate. Each
///   beat computes how many ticks are "owed" from wall-clock time and emits
///   them as a single batch. This keeps the event-loop cost flat even at
///   hundreds of ticks per second and is robust to timer jitter.
/// * Each tick picks a random symbol, so per-symbol arrivals are irregular
///   like a real tape.
/// * Moves are a Gaussian step scaled by `1/√rate` (so volatility per second
///   is independent of tick rate) plus mild mean reversion, then rounded to
///   the ₹0.05 tick size and clamped to the circuit band. Doubles are used
///   only to *simulate*; every emitted price is exact integer paise.
class MockMarketFeed implements MarketFeed {
  MockMarketFeed({
    required List<Instrument> instruments,
    double? ticksPerSecondPerSymbol,
    math.Random? random,
    this.heartbeat = const Duration(milliseconds: 16),
  })  : assert(instruments.isNotEmpty),
        _instruments = List.unmodifiable(instruments),
        _random = random ?? math.Random(),
        _rate = ValueNotifier(_validRate(
          ticksPerSecondPerSymbol ?? FeedConfig.defaultTicksPerSecondPerSymbol,
        )),
        _lastPricePaise = {
          for (final i in instruments) i.symbol: i.previousClose.paise,
        },
        _referencePricePaise = {
          for (final i in instruments) i.symbol: i.previousClose.paise,
        };

  final Duration heartbeat;
  final List<Instrument> _instruments;
  final math.Random _random;
  final ValueNotifier<double> _rate;
  final ValueNotifier<FeedStatus> _status = ValueNotifier(FeedStatus.paused);
  final Map<String, int> _lastPricePaise;
  final Map<String, int> _referencePricePaise;
  final StreamController<List<PriceTick>> _controller =
      StreamController.broadcast();
  final Stopwatch _clock = Stopwatch();

  Timer? _timer;
  Duration _lastBeat = Duration.zero;
  double _owedTicks = 0;
  bool _disposed = false;

  static double _validRate(double value) {
    if (value.isNaN || value <= 0 || value > FeedConfig.maxTicksPerSecondPerSymbol) {
      throw ArgumentError.value(
        value,
        'ticksPerSecondPerSymbol',
        'must be in (0, ${FeedConfig.maxTicksPerSecondPerSymbol}]',
      );
    }
    return value;
  }

  @override
  Stream<List<PriceTick>> get ticks => _controller.stream;

  @override
  ValueListenable<FeedStatus> get status => _status;

  @override
  ValueListenable<double> get ticksPerSecondPerSymbol => _rate;

  @override
  void setTicksPerSecondPerSymbol(double value) {
    _rate.value = _validRate(value);
  }

  @override
  void start() {
    if (_disposed || _timer != null) return;
    _clock
      ..reset()
      ..start();
    _lastBeat = Duration.zero;
    _owedTicks = 0;
    _timer = Timer.periodic(heartbeat, (_) => _beat());
    _status.value = FeedStatus.live;
  }

  @override
  void pause() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
    if (!_disposed) _status.value = FeedStatus.paused;
  }

  @override
  void dispose() {
    pause();
    _disposed = true;
    _controller.close();
    _rate.dispose();
    _status.dispose();
  }

  void _beat() {
    final now = _clock.elapsed;
    final elapsedSeconds = (now - _lastBeat).inMicroseconds / 1e6;
    _lastBeat = now;

    final ticksPerSecondTotal = _rate.value * _instruments.length;
    _owedTicks += elapsedSeconds * ticksPerSecondTotal;

    // If the isolate stalled (debugger, backgrounding), don't dump a huge
    // burst afterwards: cap a single batch at ~250 ms worth of ticks.
    final cap = math.max(1, (ticksPerSecondTotal * 0.25).ceil());
    if (_owedTicks > cap) _owedTicks = cap.toDouble();

    final count = _owedTicks.floor();
    if (count == 0) return;
    _owedTicks -= count;
    _emit(count);
  }

  void _emit(int count) {
    if (_controller.isClosed) return;
    final timestamp = DateTime.now();
    final batch = List<PriceTick>.generate(
      count,
      (_) => _nextTick(
        _instruments[_random.nextInt(_instruments.length)],
        timestamp,
      ),
      growable: false,
    );
    _controller.add(batch);
  }

  /// Synchronously emits [count] ticks. Lets tests drive the feed without
  /// real timers.
  @visibleForTesting
  void emitTicks(int count) => _emit(count);

  /// Re-anchors the simulated random walk to a fetched live market price and
  /// previous close so simulated ticks move around real prices.
  void reanchorPrice(String symbol, Money previousClose, Money ltp) {
    if (!_lastPricePaise.containsKey(symbol)) return;
    if (previousClose.isPositive) {
      _referencePricePaise[symbol] = previousClose.paise;
    }
    if (ltp.isPositive) {
      _lastPricePaise[symbol] = ltp.paise;
    }
  }

  PriceTick _nextTick(Instrument instrument, DateTime timestamp) {
    final tickPaise = Instruments.tickSize.paise;
    final reference =
        _referencePricePaise[instrument.symbol] ?? instrument.previousClose.paise;
    final current = _lastPricePaise[instrument.symbol]!;
    final rate = _rate.value;

    final sigma = current * FeedConfig.volatilityPerSecond / math.sqrt(rate);
    final reversion =
        -(current - reference) * FeedConfig.meanReversionPerSecond / rate;
    final steps = ((reversion + sigma * _gaussian()) / tickPaise).round();

    final band = reference * FeedConfig.circuitBandPercent ~/ 100;
    final lower = _roundUpToTick(math.max(tickPaise, reference - band));
    final upper = _roundDownToTick(reference + band);
    final next = math.min(upper, math.max(lower, current + steps * tickPaise));

    _lastPricePaise[instrument.symbol] = next;
    return PriceTick(
      symbol: instrument.symbol,
      price: Money.paise(next),
      timestamp: timestamp,
    );
  }

  static int _roundDownToTick(int paise) {
    final tick = Instruments.tickSize.paise;
    return paise - paise % tick;
  }

  static int _roundUpToTick(int paise) {
    final tick = Instruments.tickSize.paise;
    final rem = paise % tick;
    return rem == 0 ? paise : paise + (tick - rem);
  }

  /// Standard normal sample (Box–Muller).
  double _gaussian() {
    var u1 = 0.0;
    while (u1 <= 1e-12) {
      u1 = _random.nextDouble();
    }
    final u2 = _random.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }
}
