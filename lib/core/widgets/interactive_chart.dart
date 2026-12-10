import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/theme.dart';
import '../../core/money/inr_format.dart';
import '../../core/money/money.dart';
import '../../core/widgets/haptics.dart';
import '../../market/market_history_service.dart';
import 'tradingview_chart.dart';

/// Interactive area line chart supporting real historical data, baseline
/// reference line, and touch scrubbing.
class InteractiveStockChart extends StatefulWidget {
  const InteractiveStockChart({
    super.key,
    required this.points,
    required this.color,
    this.referencePrice,
    this.height = 148,
    this.onScrub,
    this.loading = false,
  });

  final List<ChartPoint> points;
  final Color color;
  final Money? referencePrice;
  final double height;
  final ValueChanged<ChartPoint?>? onScrub;
  final bool loading;

  @override
  State<InteractiveStockChart> createState() => _InteractiveStockChartState();
}

class _InteractiveStockChartState extends State<InteractiveStockChart> {
  int? _activeIndex;

  void _updateScrub(Offset localPosition, double width) {
    if (widget.points.length < 2 || width <= 0) return;
    final clampedX = localPosition.dx.clamp(0.0, width);
    final ratio = clampedX / width;
    final idx = (ratio * (widget.points.length - 1))
        .round()
        .clamp(0, widget.points.length - 1);
    if (_activeIndex != idx) {
      setState(() => _activeIndex = idx);
      widget.onScrub?.call(widget.points[idx]);
    }
  }

  void _clearScrub() {
    if (_activeIndex != null) {
      setState(() => _activeIndex = null);
      widget.onScrub?.call(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) => Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onTapUp: (_) => _clearScrub(),
              onHorizontalDragStart: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _updateScrub(d.localPosition, constraints.maxWidth),
              onHorizontalDragEnd: (_) => _clearScrub(),
              onHorizontalDragCancel: _clearScrub,
              child: CustomPaint(
                painter: _InteractiveChartPainter(
                  points: widget.points,
                  color: widget.color,
                  guideColor: palette.textSecondary,
                  referencePaise: widget.referencePrice?.paise,
                  activeIndex: _activeIndex,
                ),
              ),
            ),
            if (widget.loading)
              Positioned(
                top: 8,
                right: 16,
                child: SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: palette.accent,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InteractiveChartPainter extends CustomPainter {
  _InteractiveChartPainter({
    required this.points,
    required this.color,
    required this.guideColor,
    required this.referencePaise,
    required this.activeIndex,
  });

  final List<ChartPoint> points;
  final Color color;
  final Color guideColor;
  final int? referencePaise;
  final int? activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.isEmpty) return;

    var minVal = points.first.price.paise;
    var maxVal = points.first.price.paise;
    for (final p in points) {
      final v = p.price.paise;
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    if (referencePaise != null) {
      minVal = math.min(minVal, referencePaise!);
      maxVal = math.max(maxVal, referencePaise!);
    }

    final span = math.max(1, maxVal - minVal);
    const vPad = 10.0;
    final usableHeight = math.max(1.0, size.height - vPad * 2);
    final dxStep = size.width / (points.length - 1);

    double yFor(int paise) {
      final norm = (paise - minVal) / span;
      return vPad + usableHeight * (1 - norm);
    }

    if (referencePaise != null) {
      final refY = yFor(referencePaise!);
      final dashPaint = Paint()
        ..color = guideColor.withValues(alpha: 0.25)
        ..strokeWidth = 1;
      const dashWidth = 4.0;
      const dashGap = 4.0;
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(
          Offset(x, refY),
          Offset(math.min(size.width, x + dashWidth), refY),
          dashPaint,
        );
        x += dashWidth + dashGap;
      }
    }

    final line = Path();
    final offsets = <Offset>[];
    for (var i = 0; i < points.length; i++) {
      final pt = Offset(i * dxStep, yFor(points[i].price.paise));
      offsets.add(pt);
      if (i == 0) {
        line.moveTo(pt.dx, pt.dy);
      } else {
        line.lineTo(pt.dx, pt.dy);
      }
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.30),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(fill, fillPaint);
    canvas.drawPath(line, strokePaint);

    if (activeIndex != null &&
        activeIndex! >= 0 &&
        activeIndex! < offsets.length) {
      final target = offsets[activeIndex!];
      final guidePaint = Paint()
        ..color = guideColor.withValues(alpha: 0.38)
        ..strokeWidth = 1;
      canvas.drawLine(
        Offset(target.dx, 0),
        Offset(target.dx, size.height),
        guidePaint,
      );
      canvas.drawCircle(
        target,
        6,
        Paint()..color = color.withValues(alpha: 0.28),
      );
      canvas.drawCircle(target, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_InteractiveChartPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.guideColor != guideColor ||
      oldDelegate.referencePaise != referencePaise ||
      oldDelegate.activeIndex != activeIndex ||
      oldDelegate.points != points;
}

/// Fullscreen interactive chart view launched from the ticket's expand button.
class FullscreenChartScreen extends StatefulWidget {
  const FullscreenChartScreen({
    super.key,
    required this.symbol,
    required this.name,
    required this.initialRange,
    required this.historyService,
    this.initialStyle = TradingViewChartStyle.area,
    this.subtitle,
  });

  final String symbol;
  final String name;
  final ChartRange initialRange;
  final MarketHistoryService historyService;
  final TradingViewChartStyle initialStyle;
  final String? subtitle;

  @override
  State<FullscreenChartScreen> createState() => _FullscreenChartScreenState();
}

class _FullscreenChartScreenState extends State<FullscreenChartScreen> {
  late ChartRange _range = widget.initialRange;
  late TradingViewChartStyle _style = widget.initialStyle;
  ChartPoint? _scrubbed;
  bool _loading = false;
  bool _showVolume = true;
  bool _showMa = true;
  bool _showEma = false;
  bool _showBollinger = false;
  bool _showVwap = false;
  bool _logScale = false;
  bool _showGrid = true;
  int _fitToken = 0;

  @override
  void initState() {
    super.initState();
    _loadRange(_range);
  }

  Future<void> _loadRange(ChartRange range) async {
    setState(() {
      _range = range;
      _scrubbed = null;
      _loading = widget.historyService.cached(widget.symbol, range) == null;
    });
    await widget.historyService.fetchSeries(widget.symbol, range);
    if (mounted) setState(() => _loading = false);
  }

  void _openIndicatorsSheet() {
    Haptics.selection();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final palette = AppPalette.of(ctx);
          void update(VoidCallback fn) {
            Haptics.selection();
            setState(fn);
            setSheetState(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Technical Indicators & Overlays',
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'TradingView Lightweight Charts overlays',
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _indicatorSwitch(
                    palette: palette,
                    title: 'Volume Histogram',
                    subtitle: 'Relative buy/sell bar volume',
                    dotColor: palette.accent,
                    value: _showVolume,
                    onChanged: (v) => update(() => _showVolume = v),
                  ),
                  _indicatorSwitch(
                    palette: palette,
                    title: 'SMA (9)',
                    subtitle: '9-period Simple Moving Average',
                    dotColor: const Color(0xFFF59E0B),
                    value: _showMa,
                    onChanged: (v) => update(() => _showMa = v),
                  ),
                  _indicatorSwitch(
                    palette: palette,
                    title: 'EMA (20)',
                    subtitle: '20-period Exponential Moving Average',
                    dotColor: const Color(0xFF38BDF8),
                    value: _showEma,
                    onChanged: (v) => update(() => _showEma = v),
                  ),
                  _indicatorSwitch(
                    palette: palette,
                    title: 'Bollinger Bands (20, 2)',
                    subtitle: 'Upper & lower 2σ volatility envelope',
                    dotColor: const Color(0xFFA855F7),
                    value: _showBollinger,
                    onChanged: (v) => update(() => _showBollinger = v),
                  ),
                  _indicatorSwitch(
                    palette: palette,
                    title: 'VWAP',
                    subtitle: 'Volume-Weighted Average Price',
                    dotColor: const Color(0xFFEC4899),
                    value: _showVwap,
                    onChanged: (v) => update(() => _showVwap = v),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _indicatorSwitch({
    required AppPalette palette,
    required String title,
    required String subtitle,
    required Color dotColor,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: palette.textPrimary,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: palette.textSecondary, fontSize: 11.5),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  IconData _iconForStyle(TradingViewChartStyle s) => switch (s) {
        TradingViewChartStyle.candles => LucideIcons.chartCandlestick,
        TradingViewChartStyle.bars => LucideIcons.chartColumn,
        TradingViewChartStyle.line => LucideIcons.chartLine,
        TradingViewChartStyle.area => LucideIcons.trendingUp,
      };

  @override
  Widget build(BuildContext context) {
    final series = widget.historyService.cached(widget.symbol, _range);
    final points = series?.points ?? const <ChartPoint>[];
    final latest = points.isNotEmpty ? points.last.price : Money.zero;
    final palette = AppPalette.of(context);
    final ref = series?.referencePrice ?? latest;
    final displayPrice = _scrubbed?.price ?? latest;
    final change = displayPrice - ref;
    final percent = Percent.ratio(change, ref);
    final isNeg = change.isNegative;
    final activePoint = _scrubbed ?? (points.isNotEmpty ? points.last : null);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.name, style: const TextStyle(fontSize: 16.5)),
            Text(
              widget.subtitle ?? 'NSE · ${widget.symbol} · TradingView',
              style: TextStyle(fontSize: 11, color: palette.textSecondary),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<TradingViewChartStyle>(
            tooltip: 'Chart type (${_style.label})',
            icon: Icon(_iconForStyle(_style), size: 20),
            onSelected: (next) {
              Haptics.selection();
              setState(() => _style = next);
            },
            itemBuilder: (_) => [
              for (final s in TradingViewChartStyle.values)
                PopupMenuItem(
                  value: s,
                  child: Row(
                    children: [
                      Icon(_iconForStyle(s), size: 17),
                      const SizedBox(width: 10),
                      Expanded(child: Text(s.label)),
                      if (s == _style)
                        Icon(LucideIcons.check, size: 16, color: palette.accent),
                    ],
                  ),
                ),
            ],
          ),
          IconButton(
            tooltip: 'Indicators (SMA, EMA, BB, VWAP, VOL)',
            icon: const Icon(LucideIcons.slidersHorizontal, size: 19),
            onPressed: _openIndicatorsSheet,
          ),
          IconButton(
            tooltip: 'Reset zoom',
            icon: const Icon(LucideIcons.refreshCw, size: 18),
            onPressed: () {
              Haptics.light();
              setState(() {
                _scrubbed = null;
                _fitToken++;
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    displayPrice.isPositive ? formatInr(displayPrice) : '—',
                    style: AppText.numeric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${formatInr(change, signed: true, symbol: false)} '
                      '(${formatPercent(percent)}) ${isNeg ? '▼' : '▲'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.numeric.copyWith(
                        color: isNeg ? palette.lossText : palette.gainText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (_scrubbed != null)
                    Text(
                      formatDateTime(_scrubbed!.time),
                      style: AppText.numeric.copyWith(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                ],
              ),
              if (activePoint != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      _ohlcTag(
                        palette,
                        'O',
                        formatInr(activePoint.open, symbol: false),
                      ),
                      _ohlcTag(
                        palette,
                        'H',
                        formatInr(activePoint.high, symbol: false),
                      ),
                      _ohlcTag(
                        palette,
                        'L',
                        formatInr(activePoint.low, symbol: false),
                      ),
                      _ohlcTag(
                        palette,
                        'C',
                        formatInr(activePoint.close, symbol: false),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  _legendChip(
                    palette: palette,
                    label: 'VOL',
                    dotColor: palette.accent,
                    active: _showVolume,
                    onTap: () => setState(() => _showVolume = !_showVolume),
                  ),
                  _legendChip(
                    palette: palette,
                    label: 'SMA9',
                    dotColor: const Color(0xFFF59E0B),
                    active: _showMa,
                    onTap: () => setState(() => _showMa = !_showMa),
                  ),
                  _legendChip(
                    palette: palette,
                    label: 'EMA20',
                    dotColor: const Color(0xFF38BDF8),
                    active: _showEma,
                    onTap: () => setState(() => _showEma = !_showEma),
                  ),
                  _legendChip(
                    palette: palette,
                    label: 'BB',
                    dotColor: const Color(0xFFA855F7),
                    active: _showBollinger,
                    onTap: () =>
                        setState(() => _showBollinger = !_showBollinger),
                  ),
                  _legendChip(
                    palette: palette,
                    label: 'VWAP',
                    dotColor: const Color(0xFFEC4899),
                    active: _showVwap,
                    onTap: () => setState(() => _showVwap = !_showVwap),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: points.length < 2
                    ? Center(
                        child: _loading
                            ? CircularProgressIndicator(
                                color: palette.accent,
                              )
                            : Text(
                                'No chart history available offline',
                                style: TextStyle(color: palette.textSecondary),
                              ),
                      )
                    : TradingViewChart(
                        points: points,
                        isPositive: !isNeg,
                        style: _style,
                        referencePrice: _range == ChartRange.oneDay ? ref : null,
                        showVolume: _showVolume,
                        showMa: _showMa,
                        showEma: _showEma,
                        showBollinger: _showBollinger,
                        showVwap: _showVwap,
                        logScale: _logScale,
                        showGrid: _showGrid,
                        fitToken: _fitToken,
                        height: double.infinity,
                        loading: _loading,
                        onScrub: (p) => setState(() => _scrubbed = p),
                      ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final r in ChartRange.values)
                            GestureDetector(
                              onTap: () {
                                Haptics.selection();
                                _loadRange(r);
                              },
                              child: Container(
                                margin: const EdgeInsets.only(right: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: r == _range
                                      ? AppColors.accentGlow
                                          .withValues(alpha: 0.22)
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  r.label,
                                  style: TextStyle(
                                    color: r == _range
                                        ? palette.accent
                                        : palette.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _legendChip(
                    palette: palette,
                    label: 'LOG',
                    active: _logScale,
                    onTap: () => setState(() => _logScale = !_logScale),
                  ),
                  const SizedBox(width: 4),
                  _legendChip(
                    palette: palette,
                    label: 'GRID',
                    active: _showGrid,
                    onTap: () => setState(() => _showGrid = !_showGrid),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _ohlcTag(AppPalette palette, String k, String v) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$k ',
          style: TextStyle(
            color: palette.textSecondary,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          v,
          style: AppText.numeric.copyWith(
            color: palette.textPrimary,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _legendChip({
    required AppPalette palette,
    required String label,
    required bool active,
    required VoidCallback onTap,
    Color? dotColor,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        Haptics.selection();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? AppColors.accentGlow.withValues(alpha: 0.16)
              : palette.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: active ? dotColor : palette.textSecondary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: active ? palette.accent : palette.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
