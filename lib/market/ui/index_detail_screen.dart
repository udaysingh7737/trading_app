import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/money/inr_format.dart';
import '../../core/money/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/company_logo.dart';
import '../../core/widgets/haptics.dart';
import '../../core/widgets/interactive_chart.dart';
import '../../core/widgets/sparkline.dart';
import '../../core/widgets/tradingview_chart.dart';
import '../../features/trading/ui/order_ticket_screen.dart';
import '../index_spec.dart';
import '../instrument.dart';
import '../market_feed.dart';
import '../market_history_service.dart';
import '../quote.dart';

/// Read-only detail view for a benchmark market index (SENSEX, NIFTY 50,
/// BANK NIFTY) with TradingView Lightweight Charts, range metrics, and live
/// constituent stocks. Indices cannot be bought or sold directly.
class IndexDetailScreen extends StatefulWidget {
  const IndexDetailScreen({super.key, required this.spec});

  final MarketIndexSpec spec;

  static Future<void> open(BuildContext context, MarketIndexSpec spec) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => IndexDetailScreen(spec: spec),
        ),
      );

  @override
  State<IndexDetailScreen> createState() => _IndexDetailScreenState();
}

class _IndexDetailScreenState extends State<IndexDetailScreen> {
  ChartRange _range = ChartRange.oneDay;
  TradingViewChartStyle _chartStyle = TradingViewChartStyle.area;
  bool _loadingChart = false;
  ChartPoint? _scrubbed;
  final List<ChartPoint> _fallbackPoints = [];

  late AppServices _services;
  Listenable? _listenable;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _services = AppScope.of(context);
    _listenable ??= Listenable.merge([
      _services.prices.watchAll(widget.spec.constituents),
      _services.history,
    ]);
    if (!_initialized) {
      _initialized = true;
      _seedFallbackPoints();
      if (_services.feed.status.value == FeedStatus.live ||
          _services.history.cached(widget.spec.name, _range) != null) {
        unawaited(_loadRange(_range));
      }
    }
  }

  void _seedFallbackPoints() {
    if (_fallbackPoints.isNotEmpty) return;
    final live = widget.spec.computeLiveValue(
      _services.prices,
      _services.history,
    );
    final hist = SparklineHistory(
      seedKey: widget.spec.name,
      initialValue: widget.spec.previousClose.paise,
      capacity: 24,
    );
    final now = DateTime.now();
    final pts = hist.points;
    for (var i = 0; i < pts.length; i++) {
      _fallbackPoints.add(
        ChartPoint(
          time: now.subtract(Duration(minutes: (pts.length - 1 - i) * 5)),
          price: Money.paise(pts[i]),
        ),
      );
    }
    if (_fallbackPoints.last.price != live) {
      _fallbackPoints.add(ChartPoint(time: now, price: live));
    }
  }

  Future<void> _loadRange(ChartRange range, {bool force = false}) async {
    setState(() {
      _range = range;
      _scrubbed = null;
      _loadingChart =
          force || _services.history.cached(widget.spec.name, range) == null;
    });
    await _services.history.fetchSeries(
      widget.spec.name,
      range,
      forceRefresh: force,
    );
    if (mounted) setState(() => _loadingChart = false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.accentGlow.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: palette.accent.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(
                LucideIcons.chartColumn,
                size: 18,
                color: palette.accent,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.spec.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    widget.spec.exchangeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh index data',
            icon: const Icon(LucideIcons.refreshCw, size: 19),
            onPressed: () {
              Haptics.light();
              _loadRange(_range, force: true);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _listenable!,
          builder: (context, _) => _buildBody(context),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final palette = AppPalette.of(context);
    final liveValue = widget.spec.computeLiveValue(
      _services.prices,
      _services.history,
    );
    final oneDaySeries =
        _services.history.cached(widget.spec.name, ChartRange.oneDay);
    final activeSeries = _services.history.cached(widget.spec.name, _range);

    final dayPrevClose = oneDaySeries?.previousClose ?? widget.spec.previousClose;
    final refPrice = _range == ChartRange.oneDay
        ? dayPrevClose
        : (activeSeries?.referencePrice ?? dayPrevClose);

    final points = _resolvePoints(activeSeries, liveValue);
    final displayValue = _scrubbed?.price ?? liveValue;
    final change = displayValue - refPrice;
    final percent = Percent.ratio(change, refPrice);
    final isNeg = change.isNegative;

    var high = oneDaySeries?.dayHigh ?? liveValue;
    var low = oneDaySeries?.dayLow ?? liveValue;
    for (final p in points) {
      if (p.high > high) high = p.high;
      if (p.low < low) low = p.low;
    }
    final open = points.isNotEmpty ? points.first.open : dayPrevClose;

    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 6, 0, 24),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                flex: 54,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatInr(displayValue, symbol: false),
                        style: AppText.numeric.copyWith(
                          color: palette.textPrimary,
                          fontSize: 31,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        _scrubbed != null
                            ? '${formatInr(change, signed: true, symbol: false)} '
                                '(${formatPercent(percent)}) · ${formatDateTime(_scrubbed!.time)}'
                            : '${formatInr(change, signed: true, symbol: false)} '
                                '(${formatPercent(percent)}) ${isNeg ? '▼' : '▲'}',
                        style: AppText.numeric.copyWith(
                          color: change.isZero
                              ? palette.textSecondary
                              : (isNeg ? palette.lossText : palette.gainText),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 46,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _IndexStat(
                      label: 'High',
                      value: formatInr(high, symbol: false),
                    ),
                    const SizedBox(height: 4),
                    _IndexStat(
                      label: 'Low',
                      value: formatInr(low, symbol: false),
                    ),
                    const SizedBox(height: 4),
                    _IndexStat(
                      label: 'Prev. Close',
                      value: formatInr(dayPrevClose, symbol: false),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TradingViewChart(
          points: points,
          isPositive: !isNeg,
          style: _chartStyle,
          referencePrice: _range == ChartRange.oneDay ? refPrice : null,
          height: 210,
          loading: _loadingChart,
          onScrub: (p) => setState(() => _scrubbed = p),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final range in ChartRange.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: GestureDetector(
                            onTap: () {
                              Haptics.selection();
                              _loadRange(range);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _range == range
                                    ? AppColors.accentGlow
                                        .withValues(alpha: 0.22)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                range.label,
                                style: TextStyle(
                                  color: _range == range
                                      ? palette.accent
                                      : palette.textSecondary,
                                  fontSize: 12.5,
                                  fontWeight: _range == range
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: _chartStyle == TradingViewChartStyle.area
                    ? 'Candlestick view'
                    : 'Area view',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    Haptics.selection();
                    setState(() {
                      _chartStyle = _chartStyle == TradingViewChartStyle.area
                          ? TradingViewChartStyle.candles
                          : TradingViewChartStyle.area;
                    });
                  },
                  child: Container(
                    width: 34,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _chartStyle == TradingViewChartStyle.candles
                          ? AppColors.accentGlow.withValues(alpha: 0.2)
                          : palette.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _chartStyle == TradingViewChartStyle.candles
                            ? palette.accent.withValues(alpha: 0.45)
                            : palette.border,
                      ),
                    ),
                    child: Icon(
                      _chartStyle == TradingViewChartStyle.area
                          ? LucideIcons.chartCandlestick
                          : LucideIcons.chartLine,
                      size: 17,
                      color: _chartStyle == TradingViewChartStyle.candles
                          ? palette.accent
                          : palette.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  Haptics.light();
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => FullscreenChartScreen(
                        symbol: widget.spec.name,
                        name: widget.spec.name,
                        subtitle:
                            '${widget.spec.exchangeLabel} · TradingView',
                        initialRange: _range,
                        initialStyle: _chartStyle,
                        historyService: _services.history,
                      ),
                    ),
                  );
                },
                child: Container(
                  width: 34,
                  height: 30,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: palette.border),
                  ),
                  child: Icon(
                    LucideIcons.maximize2,
                    size: 16,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_range.label} Performance',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                _RangeBar(low: low, high: high, current: liveValue),
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 6),
                DetailRow(
                  label: 'Open',
                  value: formatInr(open, symbol: false),
                ),
                DetailRow(
                  label: 'Prev. Close',
                  value: formatInr(dayPrevClose, symbol: false),
                ),
                DetailRow(
                  label: 'Constituents tracked',
                  value: '${widget.spec.constituents.length} stocks',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: palette.border),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.info,
                  size: 17,
                  color: Color(0xFF3B82F6),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Benchmark index — view live levels and charts. Tap any '
                    'constituent stock below to place a Buy or Sell order.',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Constituent Stocks (${widget.spec.constituents.length})',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Divider(),
        for (final symbol in widget.spec.constituents) ...[
          _ConstituentRow(symbol: symbol),
          const Divider(),
        ],
      ],
    );
  }

  List<ChartPoint> _resolvePoints(ChartSeries? series, Money liveValue) {
    if (series != null && series.points.length >= 2) {
      if (_range == ChartRange.oneDay) {
        final merged = List<ChartPoint>.from(series.points);
        if (merged.last.price != liveValue) {
          merged.add(ChartPoint(time: DateTime.now(), price: liveValue));
        }
        return merged;
      }
      return series.points;
    }
    return _fallbackPoints;
  }
}

class _IndexStat extends StatelessWidget {
  const _IndexStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: AppText.numeric.copyWith(
              color: palette.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _RangeBar extends StatelessWidget {
  const _RangeBar({
    required this.low,
    required this.high,
    required this.current,
  });

  final Money low;
  final Money high;
  final Money current;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final span = high.paise - low.paise;
    final ratio = span <= 0
        ? 0.5
        : ((current.paise - low.paise) / span).clamp(0.0, 1.0);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Low ${formatInr(low, symbol: false)}',
                  style: AppText.numeric.copyWith(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  'High ${formatInr(high, symbol: false)}',
                  style: AppText.numeric.copyWith(
                    color: palette.textSecondary,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            final dotX = (constraints.maxWidth - 10) * ratio;
            return Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 5,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Container(
                  height: 5,
                  width: dotX + 5,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.loss, AppColors.accent],
                    ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                Positioned(
                  left: dotX,
                  child: Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.accent,
                      border: Border.all(color: palette.background, width: 1.5),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ConstituentRow extends StatelessWidget {
  const _ConstituentRow({required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final instrument = Instruments.bySymbol(symbol);
    if (instrument == null) return const SizedBox.shrink();
    final quote = AppScope.of(context).prices.watch(symbol);

    return InkWell(
      onTap: () {
        Haptics.light();
        OrderTicketScreen.open(context, symbol);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            CompanyLogo(symbol: symbol, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    instrument.symbol,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    instrument.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ValueListenableBuilder<Quote>(
              valueListenable: quote,
              builder: (context, q, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatInr(q.ltp),
                    style: AppText.numeric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  ChangeBadge(change: q.change, percent: q.changePercent),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
