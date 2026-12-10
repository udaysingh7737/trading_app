import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/company_logo.dart';
import '../../../core/widgets/haptics.dart';
import '../../../core/widgets/interactive_chart.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../core/widgets/sparkline.dart';
import '../../../core/widgets/tradingview_chart.dart';
import '../../../market/instrument.dart';
import '../../../market/market_history_service.dart';
import '../../../market/quote.dart';
import '../order.dart';
import 'order_history_screen.dart';
import 'place_order_screen.dart';
import 'stock_market_depth_section.dart';
import 'transaction_detail_sheet.dart';

enum _TicketMenuAction { history, refresh }

/// Buy/Sell ticket for a single stock (simulated market order) with real
/// historical charts, timeframes, and live price updates.
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  static Future<void> open(
    BuildContext context,
    String symbol, {
    OrderSide side = OrderSide.buy,
  }) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side),
        ),
      );

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  ChartRange _range = ChartRange.oneDay;
  TradingViewChartStyle _chartStyle = TradingViewChartStyle.candles;
  bool _showVolume = true;
  bool _showMa = true;
  bool _loadingChart = false;
  ChartPoint? _scrubbedPoint;
  final List<ChartPoint> _liveDayPoints = [];

  late AppServices _services;
  Listenable? _inputs;
  ValueListenable<Quote>? _quoteListenable;
  bool _initializedData = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _services = AppScope.of(context);
    if (_inputs == null && _services.prices.isKnown(widget.symbol)) {
      _quoteListenable = _services.prices.watch(widget.symbol);
      _quoteListenable!.addListener(_onLiveQuote);
      _inputs = Listenable.merge([
        _quoteListenable!,
        _services.portfolio,
        _services.history,
        _services.watchlists,
      ]);
    }
    if (!_initializedData && _services.prices.isKnown(widget.symbol)) {
      _initializedData = true;
      _seedFallbackDayPoints(_services.prices.quoteOf(widget.symbol));
      if (_services.feed.status.value.name == 'live' ||
          _services.history.cached(widget.symbol, _range) != null) {
        unawaited(_loadRange(_range));
      }
    }
  }

  void _seedFallbackDayPoints(Quote q) {
    if (_liveDayPoints.isNotEmpty) return;
    final hist = SparklineHistory(
      seedKey: widget.symbol,
      initialValue: q.previousClose.paise,
      capacity: 24,
    );
    final now = DateTime.now();
    final pts = hist.points;
    for (var i = 0; i < pts.length; i++) {
      _liveDayPoints.add(
        ChartPoint(
          time: now.subtract(Duration(minutes: (pts.length - 1 - i) * 5)),
          price: Money.paise(pts[i]),
        ),
      );
    }
    if (_liveDayPoints.last.price != q.ltp) {
      _liveDayPoints.add(ChartPoint(time: now, price: q.ltp));
    }
  }

  void _onLiveQuote() {
    final q = _quoteListenable?.value;
    if (q == null) return;
    if (_liveDayPoints.isEmpty || _liveDayPoints.last.price != q.ltp) {
      _liveDayPoints.add(
        ChartPoint(
          time: q.updatedAt ?? DateTime.now(),
          price: q.ltp,
        ),
      );
      if (_liveDayPoints.length > 180) {
        _liveDayPoints.removeAt(0);
      }
    }
  }

  Future<void> _loadRange(ChartRange range, {bool force = false}) async {
    setState(() {
      _range = range;
      _scrubbedPoint = null;
      _loadingChart = force || _services.history.cached(widget.symbol, range) == null;
    });
    await _services.history.fetchSeries(
      widget.symbol,
      range,
      forceRefresh: force,
    );
    if (mounted) {
      setState(() => _loadingChart = false);
    }
  }

  @override
  void dispose() {
    _quoteListenable?.removeListener(_onLiveQuote);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final instrument = Instruments.bySymbol(widget.symbol);
    final inputs = _inputs;
    if (instrument == null || inputs == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order')),
        body: EmptyState(
          icon: LucideIcons.circleAlert,
          title: 'Unknown stock',
          message: '"${widget.symbol}" is not available for trading.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CompanyLogo(symbol: instrument.symbol, size: 34),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    instrument.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'NSE · ${instrument.symbol}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ListenableBuilder(
            listenable: _services.watchlists,
            builder: (context, _) {
              final selected = _services.watchlists.selected;
              final inWatchlist = selected?.contains(widget.symbol) ?? false;
              return IconButton(
                tooltip: inWatchlist
                    ? 'Remove from watchlist'
                    : 'Add to watchlist',
                icon: Icon(
                  LucideIcons.bookmark,
                  color: inWatchlist ? palette.accent : palette.textPrimary,
                ),
                onPressed: selected == null
                    ? null
                    : () {
                        Haptics.light();
                        if (inWatchlist) {
                          _services.watchlists.removeSymbol(
                            selected.id,
                            widget.symbol,
                          );
                        } else {
                          _services.watchlists.addSymbol(
                            selected.id,
                            widget.symbol,
                          );
                        }
                      },
              );
            },
          ),
          PopupMenuButton<_TicketMenuAction>(
            tooltip: 'More options',
            onSelected: (action) {
              switch (action) {
                case _TicketMenuAction.history:
                  OrderHistoryScreen.open(context);
                case _TicketMenuAction.refresh:
                  _loadRange(_range, force: true);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _TicketMenuAction.history,
                child: Text('Order history'),
              ),
              PopupMenuItem(
                value: _TicketMenuAction.refresh,
                child: Text('Refresh market data'),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: inputs,
          builder: (context, _) => _buildForm(context, instrument),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, Instrument instrument) {
    final palette = AppPalette.of(context);
    final quoteListenable = _services.prices.watch(widget.symbol);
    final quote = quoteListenable.value;
    final portfolio = _services.portfolio;
    final holding = portfolio.holdingOf(widget.symbol);

    final series = _services.history.cached(widget.symbol, _range);
    final chartPoints = _resolveChartPoints(series, quote);
    final refPrice = _range == ChartRange.oneDay
        ? quote.previousClose
        : (series?.referencePrice ?? quote.previousClose);

    final chartDisplayPrice = _scrubbedPoint?.price ?? quote.ltp;
    final chartChange = chartDisplayPrice - refPrice;
    final chartPercent = Percent.ratio(chartChange, refPrice);
    final chartIsNegative = chartChange.isNegative;
    final activeCandle = _scrubbedPoint ?? chartPoints.last;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 6, 0, 16),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _QuoteHeader(
                  listenable: quoteListenable,
                  quote: quote,
                  displayPrice: chartDisplayPrice,
                  displayChange: chartChange,
                  displayPercent: chartPercent,
                  scrubbedTime: _scrubbedPoint?.time,
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _OhlcStrip(point: activeCandle),
              ),
              const SizedBox(height: 6),
              TradingViewChart(
                points: chartPoints,
                isPositive: !chartIsNegative,
                style: _chartStyle,
                referencePrice: _range == ChartRange.oneDay ? refPrice : null,
                showVolume: _showVolume,
                showMa: _showMa,
                height: 185,
                loading: _loadingChart,
                onScrub: (p) => setState(() => _scrubbedPoint = p),
              ),
              const SizedBox(height: 10),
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
                    const SizedBox(width: 6),
                    _IndicatorChip(
                      label: 'VOL',
                      active: _showVolume,
                      onTap: () {
                        Haptics.selection();
                        setState(() => _showVolume = !_showVolume);
                      },
                    ),
                    const SizedBox(width: 4),
                    _IndicatorChip(
                      label: 'MA9',
                      active: _showMa,
                      onTap: () {
                        Haptics.selection();
                        setState(() => _showMa = !_showMa);
                      },
                    ),
                    const SizedBox(width: 6),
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
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => FullscreenChartScreen(
                            symbol: instrument.symbol,
                            name: instrument.name,
                            initialRange: _range,
                            initialStyle: _chartStyle,
                            historyService: _services.history,
                          ),
                        ),
                      ),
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
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: MarketDepthCard(quote: quote),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: CircuitLimitsCard(quote: quote),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DayRangeAndOhlcCard(
                  quote: quote,
                  openPrice: chartPoints.first.open,
                ),
              ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: MarketStatsCard(
                  quote: quote,
                  openPrice: chartPoints.first.open,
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        LucideIcons.info,
                        size: 17,
                        color: Color(0xFF3B82F6),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Market order will be executed at the best available '
                          'price, which may differ from the shown price.',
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
              if (holding != null) ...[
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _StockPositionCard(
                    holdingQuantity: holding.quantity,
                    averagePrice: holding.averagePrice,
                    currentValue: holding.currentValue(quote.ltp),
                    pnl: holding.pnl(quote.ltp),
                    pnlPercent: holding.pnlPercent(quote.ltp),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _StockOrderHistoryCard(
                  symbol: widget.symbol,
                  orders: portfolio.ordersFor(widget.symbol),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
          child: Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.gain,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    Haptics.medium();
                    PlaceOrderScreen.open(
                      context,
                      widget.symbol,
                      side: OrderSide.buy,
                    );
                  },
                  child: const Text(
                    'BUY',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.loss,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    Haptics.medium();
                    PlaceOrderScreen.open(
                      context,
                      widget.symbol,
                      side: OrderSide.sell,
                    );
                  },
                  child: const Text(
                    'SELL',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<ChartPoint> _resolveChartPoints(ChartSeries? series, Quote quote) {
    if (series != null && series.points.length >= 2) {
      if (_range == ChartRange.oneDay) {
        final merged = List<ChartPoint>.from(series.points);
        if (merged.last.price != quote.ltp) {
          merged.add(
            ChartPoint(
              time: quote.updatedAt ?? DateTime.now(),
              price: quote.ltp,
            ),
          );
        }
        return merged;
      }
      return series.points;
    }
    return _liveDayPoints;
  }
}

class _QuoteHeader extends StatelessWidget {
  const _QuoteHeader({
    required this.listenable,
    required this.quote,
    required this.displayPrice,
    required this.displayChange,
    required this.displayPercent,
    required this.scrubbedTime,
  });

  final ValueListenable<Quote> listenable;
  final Quote quote;
  final Money displayPrice;
  final Money displayChange;
  final Percent displayPercent;
  final DateTime? scrubbedTime;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isNeg = displayChange.isNegative;
    final changeColor = displayChange.isZero
        ? palette.textSecondary
        : (isNeg ? palette.lossText : palette.gainText);
    final arrow = displayChange.isZero ? '' : (isNeg ? ' ▼' : ' ▲');

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          flex: 52,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PriceFlash(
                quote: listenable,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatInr(displayPrice),
                      style: AppText.numeric.copyWith(
                        color: palette.textPrimary,
                        fontSize: 31,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  scrubbedTime != null
                      ? '${formatInr(displayChange, signed: true, symbol: false)} '
                          '(${formatPercent(displayPercent)}) · ${formatDateTime(scrubbedTime!)}'
                      : '${formatInr(displayChange, signed: true, symbol: false)} '
                          '(${formatPercent(displayPercent)})$arrow',
                  style: AppText.numeric.copyWith(
                    color: changeColor,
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
          flex: 48,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _StatLine(label: 'High', value: formatInr(quote.high)),
              const SizedBox(height: 4),
              _StatLine(label: 'Low', value: formatInr(quote.low)),
              const SizedBox(height: 4),
              _StatLine(
                label: 'Prev. Close',
                value: formatInr(quote.previousClose),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({required this.label, required this.value});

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
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            label,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: 11.5,
            ),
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

class _StockPositionCard extends StatelessWidget {
  const _StockPositionCard({
    required this.holdingQuantity,
    required this.averagePrice,
    required this.currentValue,
    required this.pnl,
    required this.pnlPercent,
  });

  final int holdingQuantity;
  final Money averagePrice;
  final Money currentValue;
  final Money pnl;
  final Percent pnlPercent;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final pnlColor = pnl.isZero
        ? palette.textSecondary
        : (pnl.isNegative ? palette.lossText : palette.gainText);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Your position',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '${formatQuantity(holdingQuantity)} '
                '${holdingQuantity == 1 ? 'share' : 'shares'}',
                style: AppText.numeric.copyWith(
                  color: palette.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: LabeledValue(
                  label: 'Avg cost',
                  value: formatInr(averagePrice),
                ),
              ),
              Expanded(
                child: LabeledValue(
                  label: 'Current value',
                  value: formatInr(currentValue),
                ),
              ),
              Expanded(
                child: LabeledValue(
                  label: 'P&L',
                  value:
                      '${formatInr(pnl, signed: true)} (${formatPercent(pnlPercent)})',
                  valueColor: pnlColor,
                  crossAxisAlignment: CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StockOrderHistoryCard extends StatelessWidget {
  const _StockOrderHistoryCard({
    required this.symbol,
    required this.orders,
  });

  final String symbol;
  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your orders ($symbol)',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${orders.length}',
                style: AppText.numeric.copyWith(
                  color: palette.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (orders.isEmpty)
            Text(
              'No past orders placed for $symbol yet.',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 12.5,
              ),
            )
          else
            Column(
              children: [
                for (var i = 0; i < orders.length && i < 10; i++) ...[
                  if (i > 0) const Divider(),
                  _StockOrderRow(order: orders[i]),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _StockOrderRow extends StatelessWidget {
  const _StockOrderRow({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isBuy = order.side == OrderSide.buy;
    final tagColor = isBuy ? AppColors.gain : AppColors.loss;
    final realized = order.realizedPnl;

    return InkWell(
      onTap: () => TransactionDetailSheet.showOrder(context, order),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: tagColor.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                order.side.label.toUpperCase(),
                style: TextStyle(
                  color: tagColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${formatQuantity(order.quantity)} shares @ ${formatInr(order.price)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.numeric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    formatDateTime(order.executedAt),
                    style: AppText.numeric.copyWith(
                      color: palette.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatInr(order.value),
                  style: AppText.numeric.copyWith(
                    color: palette.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (realized != null)
                  Text(
                    'P&L ${formatInr(realized, signed: true)}',
                    style: AppText.numeric.copyWith(
                      color: realized.isNegative
                          ? palette.lossText
                          : palette.gainText,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OhlcStrip extends StatelessWidget {
  const _OhlcStrip({required this.point});

  final ChartPoint point;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bull = point.close >= point.open;
    final valColor = bull ? palette.gainText : palette.lossText;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
          _pair(palette, 'O', formatInr(point.open, symbol: false), valColor),
          _pair(palette, 'H', formatInr(point.high, symbol: false), valColor),
          _pair(palette, 'L', formatInr(point.low, symbol: false), valColor),
          _pair(palette, 'C', formatInr(point.close, symbol: false), valColor),
        ],
      ),
    );
  }

  Widget _pair(AppPalette palette, String k, String v, Color c) {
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
            color: c,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _IndicatorChip extends StatelessWidget {
  const _IndicatorChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? AppColors.accentGlow.withValues(alpha: 0.2)
              : palette.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active
                ? palette.accent.withValues(alpha: 0.45)
                : palette.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? palette.accent : palette.textSecondary,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
