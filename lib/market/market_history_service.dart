import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/money/money.dart';
import 'instrument.dart';
import 'market_feed.dart';
import 'mock_market_feed.dart';
import 'price_store.dart';
import 'quote.dart';

enum ChartRange {
  oneDay('1D', '1d', '5m'),
  oneWeek('1W', '5d', '15m'),
  oneMonth('1M', '1mo', '1d'),
  threeMonths('3M', '3mo', '1d'),
  oneYear('1Y', '1y', '1wk'),
  fiveYears('5Y', '5y', '1mo');

  const ChartRange(this.label, this.yahooRange, this.yahooInterval);

  final String label;
  final String yahooRange;
  final String yahooInterval;
}

@immutable
class ChartPoint {
  const ChartPoint({
    required this.time,
    required this.price,
    Money? open,
    Money? high,
    Money? low,
  })  : open = open ?? price,
        high = high ?? price,
        low = low ?? price;

  final DateTime time;
  final Money price;
  final Money open;
  final Money high;
  final Money low;

  Money get close => price;
}

@immutable
class ChartSeries {
  const ChartSeries({
    required this.symbol,
    required this.range,
    required this.points,
    required this.previousClose,
    required this.currentPrice,
    required this.dayHigh,
    required this.dayLow,
    required this.isFromNetwork,
  });

  final String symbol;
  final ChartRange range;
  final List<ChartPoint> points;
  final Money previousClose;
  final Money currentPrice;
  final Money dayHigh;
  final Money dayLow;
  final bool isFromNetwork;

  Money get referencePrice =>
      range == ChartRange.oneDay || points.isEmpty ? previousClose : points.first.price;
}

/// Fetches real NSE stock & index histories and current quotes from Yahoo
/// Finance's public chart endpoint, keeping an in-memory cache per
/// `(symbol, range)`.
class MarketHistoryService extends ChangeNotifier {
  MarketHistoryService({
    required PriceStore prices,
    required MarketFeed feed,
    HttpClient? httpClient,
  })  : _prices = prices,
        _feed = feed,
        _client = httpClient ?? HttpClient()
          ..connectionTimeout = const Duration(seconds: 6);

  static const Map<String, String> indexYahooSymbols = {
    'SENSEX': '%5EBSESN',
    'NIFTY 50': '%5ENSEI',
    'BANK NIFTY': '%5ENSEBANK',
  };

  final PriceStore _prices;
  final MarketFeed _feed;
  final HttpClient _client;

  final Map<(String, ChartRange), ChartSeries> _cache = {};
  final Map<String, Future<ChartSeries?>> _inflight = {};
  bool _disposed = false;

  ChartSeries? cached(String symbol, ChartRange range) =>
      _cache[(symbol, range)];

  /// Fetches real 1D histories and live snapshots for all 10 NSE stocks and
  /// the 3 headline indices, seeding [PriceStore] and re-anchoring
  /// [MockMarketFeed] so simulated ticks continue from real market prices.
  Future<void> bootstrapAll() async {
    final futures = <Future<void>>[
      for (final instrument in Instruments.all)
        fetchSeries(instrument.symbol, ChartRange.oneDay).then((series) {
          if (series == null || _disposed) return;
          _applyRealQuote(instrument.symbol, series);
        }),
      for (final indexName in indexYahooSymbols.keys)
        fetchSeries(indexName, ChartRange.oneDay).then((_) {}),
    ];
    await Future.wait(futures);
  }

  void _applyRealQuote(String symbol, ChartSeries series) {
    final existing = _prices.quoteOf(symbol);
    final ltp = series.currentPrice.isPositive ? series.currentPrice : existing.ltp;
    final prevClose =
        series.previousClose.isPositive ? series.previousClose : existing.previousClose;
    final high = series.dayHigh.isPositive ? Money.max(series.dayHigh, ltp) : ltp;
    final low = series.dayLow.isPositive ? Money.min(series.dayLow, ltp) : ltp;

    _prices.seedQuote(
      Quote(
        symbol: symbol,
        ltp: ltp,
        previousClose: prevClose,
        high: high,
        low: low,
        direction: ltp > existing.ltp
            ? PriceDirection.up
            : ltp < existing.ltp
                ? PriceDirection.down
                : PriceDirection.unchanged,
        tickCount: existing.tickCount,
        updatedAt: DateTime.now(),
      ),
    );

    final feed = _feed;
    if (feed is MockMarketFeed) {
      feed.reanchorPrice(symbol, prevClose, ltp);
    }
  }

  /// Fetches (or returns cached) historical series for [symbol] and [range].
  Future<ChartSeries?> fetchSeries(
    String symbol,
    ChartRange range, {
    bool forceRefresh = false,
  }) async {
    final key = (symbol, range);
    if (!forceRefresh && _cache.containsKey(key)) {
      return _cache[key];
    }

    final inflightKey = '$symbol/${range.name}';
    final existing = _inflight[inflightKey];
    if (existing != null) return existing;

    final future = _fetchFromNetwork(symbol, range);
    _inflight[inflightKey] = future;
    try {
      final result = await future;
      if (result != null && !_disposed) {
        _cache[key] = result;
        notifyListeners();
      }
      return result;
    } finally {
      unawaited(_inflight.remove(inflightKey));
    }
  }

  Future<ChartSeries?> _fetchFromNetwork(String symbol, ChartRange range) async {
    final yahooSymbol = indexYahooSymbols[symbol] ??
        Instruments.bySymbol(symbol)?.yahooSymbol;
    if (yahooSymbol == null) return null;

    final uri = Uri.parse(
      'https://query1.finance.yahoo.com/v8/finance/chart/$yahooSymbol'
      '?range=${range.yahooRange}&interval=${range.yahooInterval}',
    );

    try {
      final request = await _client.getUrl(uri).timeout(
            const Duration(seconds: 6),
          );
      request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final response = await request.close().timeout(
            const Duration(seconds: 6),
          );
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return null;
      }
      final body = await utf8.decodeStream(response).timeout(
            const Duration(seconds: 6),
          );
      final parsed = parseYahooChart(symbol, range, body);
      return parsed;
    } catch (e) {
      debugPrint('MarketHistoryService: failed $symbol (${range.label}): $e');
      return null;
    }
  }

  @visibleForTesting
  ChartSeries? parseYahooChart(
    String symbol,
    ChartRange range,
    String jsonText,
  ) {
    final root = jsonDecode(jsonText);
    if (root is! Map<String, dynamic>) return null;
    final chart = root['chart'];
    if (chart is! Map<String, dynamic>) return null;
    final results = chart['result'];
    if (results is! List || results.isEmpty) return null;
    final first = results.first;
    if (first is! Map<String, dynamic>) return null;

    final meta = first['meta'] as Map<String, dynamic>? ?? const {};
    final timestamps = first['timestamp'] as List? ?? const [];
    final indicators = first['indicators'] as Map<String, dynamic>? ?? const {};
    final quotesList = indicators['quote'] as List? ?? const [];
    final quoteObj = quotesList.isNotEmpty && quotesList.first is Map<String, dynamic>
        ? quotesList.first as Map<String, dynamic>
        : const <String, dynamic>{};
    final opens = quoteObj['open'] as List? ?? const [];
    final highs = quoteObj['high'] as List? ?? const [];
    final lows = quoteObj['low'] as List? ?? const [];
    final closes = quoteObj['close'] as List? ?? const [];

    final points = <ChartPoint>[];
    final count = timestamps.length < closes.length
        ? timestamps.length
        : closes.length;
    for (var i = 0; i < count; i++) {
      final ts = timestamps[i];
      final close = closes[i];
      if (ts is! num || close is! num) continue;
      final price = _moneyFromNum(close);
      if (price == null || !price.isPositive) continue;
      final open = i < opens.length ? _moneyFromNum(opens[i]) : null;
      final high = i < highs.length ? _moneyFromNum(highs[i]) : null;
      final low = i < lows.length ? _moneyFromNum(lows[i]) : null;
      points.add(
        ChartPoint(
          time: DateTime.fromMillisecondsSinceEpoch(ts.toInt() * 1000),
          price: price,
          open: open != null && open.isPositive ? open : price,
          high: high != null && high.isPositive ? high : price,
          low: low != null && low.isPositive ? low : price,
        ),
      );
    }

    final prevClose = _moneyFromNum(
          meta['chartPreviousClose'] ?? meta['previousClose'],
        ) ??
        (points.isNotEmpty ? points.first.price : Money.zero);
    final currentPrice = _moneyFromNum(meta['regularMarketPrice']) ??
        (points.isNotEmpty ? points.last.price : prevClose);
    final dayHigh = _moneyFromNum(meta['regularMarketDayHigh']) ?? currentPrice;
    final dayLow = _moneyFromNum(meta['regularMarketDayLow']) ?? currentPrice;

    if (points.isEmpty && !currentPrice.isPositive) return null;

    return ChartSeries(
      symbol: symbol,
      range: range,
      points: points,
      previousClose: prevClose,
      currentPrice: currentPrice,
      dayHigh: dayHigh,
      dayLow: dayLow,
      isFromNetwork: true,
    );
  }

  static Money? _moneyFromNum(Object? value) {
    if (value is! num || !value.isFinite) return null;
    return Money.parse(value.toStringAsFixed(2));
  }

  @override
  void dispose() {
    _disposed = true;
    _client.close(force: true);
    super.dispose();
  }
}
