import 'package:flutter/foundation.dart';

import '../core/money/money.dart';
import 'instrument.dart';

/// One trade print emitted by a [MarketFeed].
@immutable
class PriceTick {
  const PriceTick({
    required this.symbol,
    required this.price,
    required this.timestamp,
  });

  final String symbol;
  final Money price;
  final DateTime timestamp;

  @override
  String toString() => 'PriceTick($symbol @ $price)';
}

enum PriceDirection { up, down, unchanged }

/// Latest market state for a single symbol.
///
/// Immutable: every tick produces a new [Quote], so listeners can rely on
/// identity changes and never observe a half-updated value.
@immutable
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.high,
    required this.low,
    required this.direction,
    required this.tickCount,
    this.updatedAt,
  });

  factory Quote.initial(Instrument instrument) => Quote(
        symbol: instrument.symbol,
        ltp: instrument.previousClose,
        previousClose: instrument.previousClose,
        high: instrument.previousClose,
        low: instrument.previousClose,
        direction: PriceDirection.unchanged,
        tickCount: 0,
      );

  final String symbol;

  /// Last traded price.
  final Money ltp;
  final Money previousClose;
  final Money high;
  final Money low;

  /// Direction of the most recent tick relative to the one before it.
  final PriceDirection direction;

  /// Number of ticks applied so far (useful for debugging/throughput).
  final int tickCount;
  final DateTime? updatedAt;

  Money get change => ltp - previousClose;
  Percent get changePercent => Percent.ratio(change, previousClose);

  Quote applyTick(PriceTick tick) {
    assert(tick.symbol == symbol, 'Tick for ${tick.symbol} applied to $symbol');
    final price = tick.price;
    return Quote(
      symbol: symbol,
      ltp: price,
      previousClose: previousClose,
      high: Money.max(high, price),
      low: Money.min(low, price),
      direction: price > ltp
          ? PriceDirection.up
          : price < ltp
              ? PriceDirection.down
              : PriceDirection.unchanged,
      tickCount: tickCount + 1,
      updatedAt: tick.timestamp,
    );
  }
}
