import '../core/money/money.dart';
import 'market_history_service.dart';
import 'price_store.dart';

/// Metadata and live basket computation for benchmark Indian indices.
class MarketIndexSpec {
  const MarketIndexSpec({
    required this.name,
    required this.exchangeLabel,
    required this.previousClose,
    required this.constituents,
  });

  final String name;
  final String exchangeLabel;
  final Money previousClose;
  final List<String> constituents;

  static const List<MarketIndexSpec> all = [
    MarketIndexSpec(
      name: 'SENSEX',
      exchangeLabel: 'BSE · Benchmark Index',
      previousClose: Money.paise(8277748),
      constituents: [
        'RELIANCE',
        'TCS',
        'INFY',
        'HDFCBANK',
        'ICICIBANK',
        'SBIN',
        'ITC',
        'LT',
        'BHARTIARTL',
        'AXISBANK',
      ],
    ),
    MarketIndexSpec(
      name: 'NIFTY 50',
      exchangeLabel: 'NSE · Benchmark Index',
      previousClose: Money.paise(2537460),
      constituents: [
        'RELIANCE',
        'TCS',
        'HDFCBANK',
        'ICICIBANK',
        'BHARTIARTL',
        'INFY',
        'SBIN',
        'LT',
      ],
    ),
    MarketIndexSpec(
      name: 'BANK NIFTY',
      exchangeLabel: 'NSE · Sectoral Index',
      previousClose: Money.paise(5692125),
      constituents: ['HDFCBANK', 'ICICIBANK', 'SBIN', 'AXISBANK'],
    ),
  ];

  Money computeLiveValue(
    PriceStore prices,
    MarketHistoryService historyService,
  ) {
    final real = historyService.cached(name, ChartRange.oneDay);
    final liveBps = _constituentAvgBps(prices);
    if (real != null && real.currentPrice.isPositive) {
      final deltaBps = liveBps - _realConstituentAvgBps(historyService);
      return real.currentPrice + real.currentPrice.scale(deltaBps, 10000);
    }
    return previousClose + previousClose.scale(liveBps, 10000);
  }

  int _constituentAvgBps(PriceStore prices) {
    var sumBps = 0;
    for (final symbol in constituents) {
      final q = prices.quoteOf(symbol);
      if (!q.previousClose.isZero) {
        sumBps += divRoundHalfAway(
          q.change.paise * 10000,
          q.previousClose.paise,
        );
      }
    }
    return divRoundHalfAway(sumBps, constituents.length);
  }

  int _realConstituentAvgBps(MarketHistoryService historyService) {
    var sumBps = 0;
    for (final symbol in constituents) {
      final s = historyService.cached(symbol, ChartRange.oneDay);
      if (s != null && s.previousClose.isPositive) {
        final diff = s.currentPrice - s.previousClose;
        sumBps += divRoundHalfAway(
          diff.paise * 10000,
          s.previousClose.paise,
        );
      }
    }
    return divRoundHalfAway(sumBps, constituents.length);
  }
}
