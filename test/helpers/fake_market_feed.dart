import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/market/market_feed.dart';
import 'package:trading_app/market/quote.dart';

/// A feed fully controlled by the test: push exact prices with [tick].
class FakeMarketFeed implements MarketFeed {
  final StreamController<List<PriceTick>> _controller =
      StreamController.broadcast(sync: true);
  final ValueNotifier<FeedStatus> _status = ValueNotifier(FeedStatus.paused);
  final ValueNotifier<double> _rate = ValueNotifier(1);

  void tick(String symbol, String rupees) => _controller.add([
        PriceTick(
          symbol: symbol,
          price: Money.parse(rupees),
          timestamp: DateTime(2026),
        ),
      ]);

  void addBatch(List<PriceTick> batch) => _controller.add(batch);

  void addError(Object error) => _controller.addError(error);

  @override
  Stream<List<PriceTick>> get ticks => _controller.stream;

  @override
  ValueListenable<FeedStatus> get status => _status;

  @override
  ValueListenable<double> get ticksPerSecondPerSymbol => _rate;

  @override
  void setTicksPerSecondPerSymbol(double value) => _rate.value = value;

  @override
  void start() => _status.value = FeedStatus.live;

  @override
  void pause() => _status.value = FeedStatus.paused;

  @override
  void dispose() {
    _controller.close();
  }
}
