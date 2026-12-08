import 'package:flutter/foundation.dart';

import 'quote.dart';

enum FeedStatus { live, paused }

/// Source of real-time prices.
///
/// The app talks only to this interface (via `PriceStore`), so the mock
/// implementation could be swapped for a WebSocket feed without touching UI.
abstract interface class MarketFeed {
  /// Ticks are delivered in batches: everything that "happened" since the
  /// previous delivery. Batching keeps per-event overhead constant no matter
  /// how high the tick rate goes. Broadcast stream.
  Stream<List<PriceTick>> get ticks;

  ValueListenable<FeedStatus> get status;

  /// Target ticks per second *for each symbol*.
  ValueListenable<double> get ticksPerSecondPerSymbol;

  void setTicksPerSecondPerSymbol(double value);

  void start();

  void pause();

  void dispose();
}
