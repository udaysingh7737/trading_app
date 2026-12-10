import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/market/instrument.dart';
import 'package:trading_app/market/market_history_service.dart';
import 'package:trading_app/market/mock_market_feed.dart';
import 'package:trading_app/market/quote.dart';
import 'package:trading_app/market/price_store.dart';

import '../helpers/fake_market_feed.dart';

void main() {
  group('MockMarketFeed', () {
    test('emits valid prices: on tick size, inside the circuit band', () async {
      final feed = MockMarketFeed(
        instruments: Instruments.all,
        ticksPerSecondPerSymbol: 20,
        random: math.Random(42),
      );
      final received = <PriceTick>[];
      final sub = feed.ticks.listen(received.addAll);

      for (var i = 0; i < 500; i++) {
        feed.emitTicks(20);
      }
      await Future<void>.delayed(Duration.zero);

      expect(received, hasLength(10000));
      for (final tick in received) {
        final instrument = Instruments.bySymbol(tick.symbol)!;
        final ref = instrument.previousClose.paise;
        expect(tick.price.paise % Instruments.tickSize.paise, 0);
        expect(tick.price.paise, greaterThanOrEqualTo(ref * 90 ~/ 100));
        expect(tick.price.paise, lessThanOrEqualTo(ref * 110 ~/ 100));
      }
      // Every symbol should have traded.
      expect(received.map((t) => t.symbol).toSet(), Instruments.symbols.toSet());

      await sub.cancel();
      feed.dispose();
    });

    test('rejects invalid tick rates', () {
      final feed = MockMarketFeed(instruments: Instruments.all);
      expect(() => feed.setTicksPerSecondPerSymbol(0), throwsArgumentError);
      expect(() => feed.setTicksPerSecondPerSymbol(-1), throwsArgumentError);
      expect(() => feed.setTicksPerSecondPerSymbol(1000), throwsArgumentError);
      feed.setTicksPerSecondPerSymbol(10);
      expect(feed.ticksPerSecondPerSymbol.value, 10);
      feed.dispose();
    });
  });

  group('PriceStore', () {
    late FakeMarketFeed feed;
    late PriceStore store;

    setUp(() {
      feed = FakeMarketFeed();
      store = PriceStore(feed: feed);
    });

    tearDown(() {
      store.dispose();
      feed.dispose();
    });

    test('a tick only notifies listeners of that symbol', () {
      var tcsNotifications = 0;
      var infyNotifications = 0;
      store.watch('TCS').addListener(() => tcsNotifications++);
      store.watch('INFY').addListener(() => infyNotifications++);

      feed.tick('TCS', '3420.05');

      expect(tcsNotifications, 1);
      expect(infyNotifications, 0);
      expect(store.quoteOf('TCS').ltp, Money.parse('3420.05'));
    });

    test('same symbol is the same source everywhere', () {
      expect(identical(store.watch('INFY'), store.watch('INFY')), isTrue);
    });

    test('tracks direction, change, high and low', () {
      feed.tick('ITC', '413.00');
      expect(store.quoteOf('ITC').direction, PriceDirection.up);
      feed.tick('ITC', '410.00');
      final q = store.quoteOf('ITC');
      expect(q.direction, PriceDirection.down);
      expect(q.change, Money.parse('-2.80')); // prev close 412.80
      expect(q.high, Money.parse('413.00'));
      expect(q.low, Money.parse('410.00'));
    });

    test('ignores malformed ticks and survives feed errors', () {
      feed.tick('UNKNOWN', '10');
      feed.tick('SBIN', '0');
      feed.addError(StateError('boom'));
      feed.tick('SBIN', '815.00');

      expect(store.rejectedTicks, 2);
      expect(store.lastError.value, isA<StateError>());
      expect(store.quoteOf('SBIN').ltp, Money.parse('815.00'));
    });

    test('unknown symbol lookups fail loudly', () {
      expect(() => store.watch('NOPE'), throwsArgumentError);
    });

    test('parses Yahoo Finance chart payload into exact integer paise', () {
      final service = MarketHistoryService(prices: store, feed: feed);
      const sampleJson = '''
      {
        "chart": {
          "result": [{
            "meta": {
              "regularMarketPrice": 1666.5,
              "chartPreviousClose": 1652.2,
              "regularMarketDayHigh": 1681.6,
              "regularMarketDayLow": 1660.1
            },
            "timestamp": [1796701500, 1796701800, 1796702100],
            "indicators": {
              "quote": [{
                "close": [1655.0, null, 1666.5]
              }]
            }
          }]
        }
      }
      ''';
      final series = service.parseYahooChart(
        'ICICIBANK',
        ChartRange.oneDay,
        sampleJson,
      );
      expect(series, isNotNull);
      expect(series!.currentPrice, Money.parse('1666.50'));
      expect(series.previousClose, Money.parse('1652.20'));
      expect(series.dayHigh, Money.parse('1681.60'));
      expect(series.dayLow, Money.parse('1660.10'));
      expect(series.points, hasLength(2));
      expect(series.points.first.price, Money.parse('1655.00'));
      expect(series.points.last.price, Money.parse('1666.50'));
      service.dispose();
    });
  });
}
