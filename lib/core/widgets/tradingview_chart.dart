import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../app/theme.dart';
import '../../core/money/money.dart';
import '../../market/market_history_service.dart';
import 'interactive_chart.dart';

enum TradingViewChartStyle {
  area('Area'),
  candles('Candles'),
  bars('OHLC Bars'),
  line('Line');

  const TradingViewChartStyle(this.label);
  final String label;
}

/// Renders an official TradingView Lightweight Charts™ view inside a WebView
/// fed by real Yahoo Finance OHLC history and live [PriceStore] ticks.
///
/// Falls back to [InteractiveStockChart] while the WebView warms up or when
/// running in headless widget tests without a native [WebViewPlatform].
class TradingViewChart extends StatefulWidget {
  const TradingViewChart({
    super.key,
    required this.points,
    required this.isPositive,
    this.style = TradingViewChartStyle.area,
    this.referencePrice,
    this.height = 175,
    this.interactive = true,
    this.showVolume = false,
    this.showMa = false,
    this.showEma = false,
    this.showBollinger = false,
    this.showVwap = false,
    this.logScale = false,
    this.showGrid = true,
    this.fitToken = 0,
    this.loading = false,
    this.onScrub,
  });

  final List<ChartPoint> points;
  final bool isPositive;
  final TradingViewChartStyle style;
  final Money? referencePrice;
  final double height;
  final bool interactive;
  final bool showVolume;
  final bool showMa;
  final bool showEma;
  final bool showBollinger;
  final bool showVwap;
  final bool logScale;
  final bool showGrid;
  final int fitToken;
  final bool loading;
  final ValueChanged<ChartPoint?>? onScrub;

  @override
  State<TradingViewChart> createState() => _TradingViewChartState();
}

class _TradingViewChartState extends State<TradingViewChart> {
  static Future<String>? _cachedLibraryFuture;

  WebViewController? _controller;
  bool _ready = false;
  bool _disposed = false;
  AppPalette? _palette;

  bool get _hasNativeWebView => WebViewPlatform.instance != null;

  @override
  void initState() {
    super.initState();
    if (_hasNativeWebView) {
      _initWebView();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextPalette = AppPalette.of(context);
    final changed = _palette?.background != nextPalette.background ||
        _palette?.isLight != nextPalette.isLight;
    _palette = nextPalette;
    if (changed && _ready && _controller != null) {
      unawaited(_controller!.setBackgroundColor(nextPalette.background));
      _pushData();
    }
  }

  String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  Future<void> _initWebView() async {
    _cachedLibraryFuture ??=
        rootBundle.loadString('assets/charts/lightweight-charts.js');
    final libraryJs = await _cachedLibraryFuture!;
    if (_disposed) return;

    final palette = _palette ?? AppPalette.dark;
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(palette.background);
    await controller.addJavaScriptChannel(
      'ScrubChannel',
      onMessageReceived: _onScrubMessage,
    );
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onPageFinished: (_) {
          if (_disposed) return;
          _ready = true;
          _pushData();
          if (mounted) setState(() {});
        },
      ),
    );

    _controller = controller;
    if (mounted) setState(() {});
    await controller.loadHtmlString(_buildHtml(libraryJs));
  }

  void _onScrubMessage(JavaScriptMessage message) {
    final callback = widget.onScrub;
    if (callback == null) return;
    final text = message.message;
    if (text == 'clear') {
      callback(null);
      return;
    }
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map<String, dynamic>) return;
      final timeSec = decoded['time'];
      final priceNum = decoded['price'];
      if (timeSec is! num || priceNum is! num) return;
      Money parseOpt(Object? raw, Money fallback) =>
          raw is num ? Money.parse(raw.toStringAsFixed(2)) : fallback;
      final close = Money.parse(priceNum.toStringAsFixed(2));
      callback(
        ChartPoint(
          time: DateTime.fromMillisecondsSinceEpoch(timeSec.toInt() * 1000),
          price: close,
          open: parseOpt(decoded['open'], close),
          high: parseOpt(decoded['high'], close),
          low: parseOpt(decoded['low'], close),
        ),
      );
    } catch (_) {
      // Ignore malformed scrub events.
    }
  }

  @override
  void didUpdateWidget(TradingViewChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready &&
        (oldWidget.points != widget.points ||
            oldWidget.isPositive != widget.isPositive ||
            oldWidget.style != widget.style ||
            oldWidget.referencePrice != widget.referencePrice ||
            oldWidget.interactive != widget.interactive ||
            oldWidget.showVolume != widget.showVolume ||
            oldWidget.showMa != widget.showMa ||
            oldWidget.showEma != widget.showEma ||
            oldWidget.showBollinger != widget.showBollinger ||
            oldWidget.showVwap != widget.showVwap ||
            oldWidget.logScale != widget.logScale ||
            oldWidget.showGrid != widget.showGrid ||
            oldWidget.fitToken != widget.fitToken)) {
      _pushData();
    }
  }

  void _pushData() {
    final controller = _controller;
    if (controller == null || !_ready) return;

    final deduped = <int, ChartPoint>{};
    for (final p in widget.points) {
      final sec = p.time.millisecondsSinceEpoch ~/ 1000;
      deduped[sec] = p;
    }
    final sortedSecs = deduped.keys.toList()..sort();

    final areaData = <Map<String, Object>>[];
    final candleData = <Map<String, Object>>[];
    final volumeData = <Map<String, Object>>[];
    for (final sec in sortedSecs) {
      final pt = deduped[sec]!;
      final closeVal = pt.close.paise / 100.0;
      final openVal = pt.open.paise / 100.0;
      final highVal = pt.high.paise / 100.0;
      final lowVal = pt.low.paise / 100.0;
      areaData.add({
        'time': sec,
        'value': closeVal,
      });
      candleData.add({
        'time': sec,
        'open': openVal,
        'high': highVal,
        'low': lowVal,
        'close': closeVal,
      });
      final rangeSpread = (highVal - lowVal).abs();
      final bodySpread = (closeVal - openVal).abs();
      final relVol = ((rangeSpread * 1.4 + bodySpread * 2.2) * 100 + 25).round();
      volumeData.add({
        'time': sec,
        'value': relVol,
        'color': closeVal >= openVal
            ? 'rgba(34, 197, 94, 0.35)'
            : 'rgba(239, 68, 68, 0.35)',
      });
    }

    final palette = _palette ?? (mounted ? AppPalette.of(context) : AppPalette.dark);
    final payload = jsonEncode({
      'mode': widget.style.name,
      'positive': widget.isPositive,
      'refPrice': widget.referencePrice == null
          ? null
          : widget.referencePrice!.paise / 100.0,
      'interactive': widget.interactive,
      'showVolume': widget.showVolume,
      'showMa': widget.showMa,
      'showEma': widget.showEma,
      'showBollinger': widget.showBollinger,
      'showVwap': widget.showVwap,
      'logScale': widget.logScale,
      'showGrid': widget.showGrid,
      'fitToken': widget.fitToken,
      'bgColor': _hex(palette.background),
      'textColor': _hex(palette.textSecondary),
      'labelBgColor': _hex(palette.surfaceElevated),
      'isLight': palette.isLight,
      'area': areaData,
      'candles': candleData,
      'volume': volumeData,
    });

    unawaited(controller.runJavaScript('window.updateChartData($payload);'));
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isPositive ? AppColors.gain : AppColors.loss;
    final fallback = InteractiveStockChart(
      points: widget.points,
      color: color,
      referencePrice: widget.referencePrice,
      height: widget.height,
      loading: widget.loading,
      onScrub: widget.onScrub,
    );

    if (!_hasNativeWebView || _controller == null) {
      return fallback;
    }

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!_ready) fallback,
          AnimatedOpacity(
            opacity: _ready ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 160),
            child: WebViewWidget(
              controller: _controller!,
              gestureRecognizers: {
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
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
                  color: AppPalette.of(context).accent,
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _buildHtml(String libraryJs) => '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
  <style>
    html, body {
      margin: 0;
      padding: 0;
      width: 100%;
      height: 100%;
      background-color: #0B0F14;
      overflow: hidden;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
    }
    #chart {
      width: 100%;
      height: 100%;
    }
  </style>
  <script>$libraryJs</script>
</head>
<body>
  <div id="chart"></div>
  <script>
    const container = document.getElementById('chart');
    const chart = LightweightCharts.createChart(container, {
      layout: {
        background: { type: 'solid', color: '#0B0F14' },
        textColor: '#8B95A5',
        fontSize: 10,
        attributionLogo: false,
      },
      grid: {
        vertLines: { visible: false },
        horzLines: { color: 'rgba(255, 255, 255, 0.05)' },
      },
      rightPriceScale: {
        visible: true,
        borderVisible: false,
        scaleMargins: { top: 0.12, bottom: 0.12 },
      },
      timeScale: {
        visible: true,
        borderVisible: false,
        timeVisible: true,
        secondsVisible: false,
      },
      crosshair: {
        mode: LightweightCharts.CrosshairMode.Normal,
        vertLine: {
          color: 'rgba(255, 255, 255, 0.25)',
          width: 1,
          style: LightweightCharts.LineStyle.Dashed,
          labelVisible: false,
        },
        horzLine: {
          color: 'rgba(255, 255, 255, 0.25)',
          width: 1,
          style: LightweightCharts.LineStyle.Dashed,
          labelBackgroundColor: '#161E28',
        },
      },
      handleScroll: {
        mouseWheel: true,
        pressedMouseMove: true,
        horzTouchDrag: true,
        vertTouchDrag: false,
      },
      handleScale: {
        axisPressedMouseMove: true,
        mouseWheel: true,
        pinch: true,
      },
    });

    const areaSeries = chart.addAreaSeries({
      lineWidth: 2,
      priceLineVisible: true,
      lastValueVisible: true,
    });

    const lineSeries = chart.addLineSeries({
      lineWidth: 2,
      priceLineVisible: true,
      lastValueVisible: true,
      visible: false,
    });

    const candleSeries = chart.addCandlestickSeries({
      upColor: '#22C55E',
      downColor: '#EF4444',
      borderVisible: false,
      wickUpColor: '#22C55E',
      wickDownColor: '#EF4444',
      priceLineVisible: true,
      lastValueVisible: true,
      visible: false,
    });

    const barSeries = chart.addBarSeries({
      upColor: '#22C55E',
      downColor: '#EF4444',
      thinBars: false,
      priceLineVisible: true,
      lastValueVisible: true,
      visible: false,
    });

    const maSeries = chart.addLineSeries({
      color: '#F59E0B',
      lineWidth: 1.4,
      priceLineVisible: false,
      lastValueVisible: false,
      crosshairMarkerVisible: false,
      visible: false,
    });

    const emaSeries = chart.addLineSeries({
      color: '#38BDF8',
      lineWidth: 1.4,
      priceLineVisible: false,
      lastValueVisible: false,
      crosshairMarkerVisible: false,
      visible: false,
    });

    const bbUpperSeries = chart.addLineSeries({
      color: 'rgba(168, 85, 247, 0.75)',
      lineWidth: 1.1,
      lineStyle: LightweightCharts.LineStyle.Dashed,
      priceLineVisible: false,
      lastValueVisible: false,
      crosshairMarkerVisible: false,
      visible: false,
    });

    const bbLowerSeries = chart.addLineSeries({
      color: 'rgba(168, 85, 247, 0.75)',
      lineWidth: 1.1,
      lineStyle: LightweightCharts.LineStyle.Dashed,
      priceLineVisible: false,
      lastValueVisible: false,
      crosshairMarkerVisible: false,
      visible: false,
    });

    const vwapSeries = chart.addLineSeries({
      color: '#EC4899',
      lineWidth: 1.3,
      lineStyle: LightweightCharts.LineStyle.Dotted,
      priceLineVisible: false,
      lastValueVisible: false,
      crosshairMarkerVisible: false,
      visible: false,
    });

    const volumeSeries = chart.addHistogramSeries({
      priceFormat: { type: 'volume' },
      priceScaleId: '',
      visible: false,
    });
    volumeSeries.priceScale().applyOptions({
      scaleMargins: { top: 0.78, bottom: 0 },
    });

    function computeSma(seriesData, period) {
      const out = [];
      let sum = 0;
      for (let i = 0; i < seriesData.length; i++) {
        sum += seriesData[i].value;
        if (i >= period) sum -= seriesData[i - period].value;
        if (i >= period - 1) {
          out.push({ time: seriesData[i].time, value: sum / period });
        }
      }
      return out;
    }

    function computeEma(seriesData, period) {
      if (!seriesData.length) return [];
      const k = 2 / (period + 1);
      const out = [{ time: seriesData[0].time, value: seriesData[0].value }];
      let ema = seriesData[0].value;
      for (let i = 1; i < seriesData.length; i++) {
        ema = seriesData[i].value * k + ema * (1 - k);
        out.push({ time: seriesData[i].time, value: ema });
      }
      return out;
    }

    function computeBollinger(seriesData, period, mult) {
      const upper = [];
      const lower = [];
      for (let i = period - 1; i < seriesData.length; i++) {
        let sum = 0;
        for (let j = i - period + 1; j <= i; j++) sum += seriesData[j].value;
        const mean = sum / period;
        let sq = 0;
        for (let j = i - period + 1; j <= i; j++) {
          const d = seriesData[j].value - mean;
          sq += d * d;
        }
        const std = Math.sqrt(sq / period);
        upper.push({ time: seriesData[i].time, value: mean + mult * std });
        lower.push({ time: seriesData[i].time, value: mean - mult * std });
      }
      return { upper, lower };
    }

    function computeVwap(candles, volumes) {
      const out = [];
      let cumPv = 0;
      let cumV = 0;
      for (let i = 0; i < candles.length; i++) {
        const c = candles[i];
        const v = (volumes[i] && volumes[i].value) ? volumes[i].value : 1;
        const tp = (c.high + c.low + c.close) / 3;
        cumPv += tp * v;
        cumV += v;
        out.push({ time: c.time, value: cumPv / Math.max(1, cumV) });
      }
      return out;
    }

    let refLine = null;
    let currentMode = 'area';
    let lastCount = 0;
    let lastFitToken = 0;

    function clearRefLine() {
      if (refLine) {
        areaSeries.removePriceLine(refLine);
        refLine = null;
      }
    }

    window.updateChartData = function(payload) {
      if (!payload) return;
      if (payload.bgColor) {
        document.documentElement.style.backgroundColor = payload.bgColor;
        document.body.style.backgroundColor = payload.bgColor;
        const gridColor = payload.isLight
          ? 'rgba(15, 23, 42, 0.06)'
          : 'rgba(255, 255, 255, 0.05)';
        const crossColor = payload.isLight
          ? 'rgba(15, 23, 42, 0.25)'
          : 'rgba(255, 255, 255, 0.25)';
        chart.applyOptions({
          layout: {
            background: { type: 'solid', color: payload.bgColor },
            textColor: payload.textColor || '#8B95A5',
          },
          grid: {
            vertLines: { visible: !!payload.showGrid, color: gridColor },
            horzLines: { visible: !!payload.showGrid, color: gridColor },
          },
          rightPriceScale: {
            mode: payload.logScale ? 1 : 0,
          },
          crosshair: {
            vertLine: { color: crossColor },
            horzLine: {
              color: crossColor,
              labelBackgroundColor: payload.labelBgColor || '#161E28',
            },
          },
        });
      }
      currentMode = payload.mode || 'area';
      const isCandles = currentMode === 'candles';
      const isBars = currentMode === 'bars';
      const isLine = currentMode === 'line';
      const isArea = currentMode === 'area';
      const lineColor = payload.positive ? '#22C55E' : '#EF4444';
      const topColor = payload.positive
        ? 'rgba(34, 197, 94, 0.30)'
        : 'rgba(239, 68, 68, 0.30)';
      const bottomColor = payload.positive
        ? 'rgba(34, 197, 94, 0.0)'
        : 'rgba(239, 68, 68, 0.0)';

      areaSeries.applyOptions({
        visible: isArea,
        lineColor: lineColor,
        topColor: topColor,
        bottomColor: bottomColor,
      });
      lineSeries.applyOptions({
        visible: isLine,
        color: lineColor,
      });
      candleSeries.applyOptions({ visible: isCandles });
      barSeries.applyOptions({ visible: isBars });
      maSeries.applyOptions({ visible: !!payload.showMa });
      emaSeries.applyOptions({ visible: !!payload.showEma });
      bbUpperSeries.applyOptions({ visible: !!payload.showBollinger });
      bbLowerSeries.applyOptions({ visible: !!payload.showBollinger });
      vwapSeries.applyOptions({ visible: !!payload.showVwap });
      volumeSeries.applyOptions({ visible: !!payload.showVolume });

      const prevCount = lastCount;
      const areaArr = payload.area || [];
      const candlesArr = payload.candles || [];
      const volArr = payload.volume || [];
      const nextCount = areaArr.length;

      areaSeries.setData(areaArr);
      lineSeries.setData(areaArr);
      candleSeries.setData(candlesArr);
      barSeries.setData(candlesArr);
      maSeries.setData(payload.showMa ? computeSma(areaArr, 9) : []);
      emaSeries.setData(payload.showEma ? computeEma(areaArr, 20) : []);
      if (payload.showBollinger) {
        const bb = computeBollinger(areaArr, 20, 2);
        bbUpperSeries.setData(bb.upper);
        bbLowerSeries.setData(bb.lower);
      } else {
        bbUpperSeries.setData([]);
        bbLowerSeries.setData([]);
      }
      vwapSeries.setData(payload.showVwap ? computeVwap(candlesArr, volArr) : []);
      volumeSeries.setData(payload.showVolume ? volArr : []);
      lastCount = nextCount;

      clearRefLine();
      if (isArea && payload.refPrice != null) {
        refLine = areaSeries.createPriceLine({
          price: payload.refPrice,
          color: payload.isLight
            ? 'rgba(15, 23, 42, 0.25)'
            : 'rgba(255, 255, 255, 0.22)',
          lineWidth: 1,
          lineStyle: LightweightCharts.LineStyle.Dashed,
          axisLabelVisible: false,
        });
      }

      if (Math.abs(nextCount - prevCount) > 2 || prevCount === 0 || payload.fitToken !== lastFitToken) {
        lastFitToken = payload.fitToken || 0;
        chart.timeScale().fitContent();
      }
    };

    chart.subscribeCrosshairMove((param) => {
      if (!window.ScrubChannel) return;
      if (!param || !param.time || !param.seriesData) {
        ScrubChannel.postMessage('clear');
        return;
      }
      const candlePoint = param.seriesData.get(candleSeries) || param.seriesData.get(barSeries);
      const activeSeries = currentMode === 'candles'
        ? candleSeries
        : (currentMode === 'bars'
          ? barSeries
          : (currentMode === 'line' ? lineSeries : areaSeries));
      const point = param.seriesData.get(activeSeries);
      if (!point) {
        ScrubChannel.postMessage('clear');
        return;
      }
      const price = point.close !== undefined ? point.close : point.value;
      if (price === undefined) {
        ScrubChannel.postMessage('clear');
        return;
      }
      ScrubChannel.postMessage(JSON.stringify({
        time: param.time,
        price: price,
        open: candlePoint && candlePoint.open !== undefined ? candlePoint.open : price,
        high: candlePoint && candlePoint.high !== undefined ? candlePoint.high : price,
        low: candlePoint && candlePoint.low !== undefined ? candlePoint.low : price,
      }));
    });

    new ResizeObserver(() => {
      chart.applyOptions({
        width: container.clientWidth,
        height: container.clientHeight,
      });
    }).observe(container);
  </script>
</body>
</html>
''';
}
