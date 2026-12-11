import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_bar_actions.dart';
import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/money/inr_format.dart';
import '../../core/money/money.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/company_logo.dart';
import '../../core/widgets/haptics.dart';
import '../../core/widgets/price_flash.dart';
import '../../core/widgets/sparkline.dart';
import '../../features/trading/ui/order_ticket_screen.dart';
import '../index_spec.dart';
import '../instrument.dart';
import '../market_feed.dart';
import '../market_history_service.dart';
import '../price_store.dart';
import '../quote.dart';
import 'feed_settings_sheet.dart';
import 'index_detail_screen.dart';

enum _MarketSort {
  standard('Default'),
  changePercent('Change %'),
  ltp('LTP'),
  symbol('Symbol');

  const _MarketSort(this.label);
  final String label;
}

/// Live overview of all instruments with market indices and throughput header.
///
/// The screen itself never rebuilds on ticks: each [MarketRow] listens to
/// exactly one symbol's quote, and sits behind a [RepaintBoundary] so a flash
/// or sparkline update repaints only that row.
class MarketsScreen extends StatefulWidget {
  const MarketsScreen({super.key});

  @override
  State<MarketsScreen> createState() => _MarketsScreenState();
}

class _MarketsScreenState extends State<MarketsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;
  String _query = '';
  _MarketSort _sort = _MarketSort.standard;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Instrument> _visibleInstruments(PriceStore prices) {
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List<Instrument>.from(Instruments.all)
        : Instruments.all
            .where(
              (i) =>
                  i.symbol.toLowerCase().contains(q) ||
                  i.name.toLowerCase().contains(q),
            )
            .toList();

    switch (_sort) {
      case _MarketSort.standard:
        break;
      case _MarketSort.symbol:
        filtered.sort((a, b) => a.symbol.compareTo(b.symbol));
      case _MarketSort.ltp:
        filtered.sort(
          (a, b) =>
              prices.quoteOf(b.symbol).ltp.compareTo(prices.quoteOf(a.symbol).ltp),
        );
      case _MarketSort.changePercent:
        filtered.sort(
          (a, b) => prices
              .quoteOf(b.symbol)
              .changePercent
              .compareTo(prices.quoteOf(a.symbol).changePercent),
        );
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final prices = AppScope.of(context).prices;
    final palette = AppPalette.of(context);
    final visible = _visibleInstruments(prices);

    return Scaffold(
      body: Column(
        children: [
          BlendedHeader(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const UserAvatarMenu(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Markets',
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.35,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Live Stock Market Insights',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textSecondary.withValues(alpha: 0.85),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  CircleActionButton(
                    icon: _searching ? LucideIcons.x : LucideIcons.search,
                    tooltip: _searching ? 'Close search' : 'Search stocks',
                    active: _searching,
                    onPressed: () {
                      Haptics.selection();
                      setState(() {
                        _searching = !_searching;
                        if (!_searching) {
                          _searchController.clear();
                          _query = '';
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  CircleActionButton(
                    icon: LucideIcons.slidersHorizontal,
                    tooltip: 'Feed settings',
                    onPressed: () {
                      Haptics.light();
                      FeedSettingsSheet.show(context);
                    },
                  ),
                  const SizedBox(width: 8),
                  const NotificationBellButton(),
                ],
              ),
            ),
          ),
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Search symbol or company...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
            const _MarketSummaryCard(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  const _SignalBarsIcon(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _query.trim().isEmpty
                          ? 'All Stocks (${visible.length})'
                          : 'Results (${visible.length})',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  PopupMenuButton<_MarketSort>(
                    tooltip: 'Sort stocks',
                    onSelected: (value) {
                      Haptics.selection();
                      setState(() => _sort = value);
                    },
                    itemBuilder: (_) => [
                      for (final sort in _MarketSort.values)
                        PopupMenuItem(
                          value: sort,
                          child: Row(
                            children: [
                              Expanded(child: Text(sort.label)),
                              if (_sort == sort)
                                Icon(
                                  LucideIcons.check,
                                  size: 16,
                                  color: palette.accent,
                                ),
                            ],
                          ),
                        ),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Sort by: ${_sort.label}',
                            style: TextStyle(
                              color: palette.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            LucideIcons.chevronDown,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? EmptyState(
                      icon: LucideIcons.search,
                      title: 'No matching stocks',
                      message: 'Try searching by symbol (e.g. RELIANCE) or name.',
                      action: FilledButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        child: const Text('Clear search'),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
                      itemCount: visible.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final instrument = visible[index];
                        return MarketRow(
                          key: ValueKey(instrument.symbol),
                          instrument: instrument,
                        );
                      },
                    ),
            ),
          ],
        ),
    );
  }
}

class _MarketSummaryCard extends StatelessWidget {
  const _MarketSummaryCard();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(16, 2, 16, 10),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                palette.accent.withValues(alpha: palette.isLight ? 0.10 : 0.14),
                palette.surface,
              ],
            ),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: palette.accent.withValues(alpha: 0.25),
            ),
          ),
          child: const FeedStatusBar(),
        ),
        const _IndicesStrip(),
      ],
    );
  }
}

class _IndicesStrip extends StatelessWidget {
  const _IndicesStrip();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < MarketIndexSpec.all.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: palette.border),
                  ),
                  child: _IndexTile(spec: MarketIndexSpec.all[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _IndexTile extends StatefulWidget {
  const _IndexTile({required this.spec});

  final MarketIndexSpec spec;

  @override
  State<_IndexTile> createState() => _IndexTileState();
}

class _IndexTileState extends State<_IndexTile> {
  late final SparklineHistory _history = SparklineHistory(
    seedKey: widget.spec.name,
    initialValue: widget.spec.previousClose.paise,
    capacity: 20,
  );
  Listenable? _listenable;
  PriceStore? _prices;
  MarketHistoryService? _historyService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final services = AppScope.of(context);
    if (_prices != services.prices || _historyService != services.history) {
      _prices = services.prices;
      _historyService = services.history;
      _listenable = Listenable.merge([
        services.prices.watchAll(widget.spec.constituents),
        services.history,
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final prices = _prices!;
    final historyService = _historyService!;
    return ListenableBuilder(
      listenable: _listenable!,
      builder: (context, _) {
        final real = historyService.cached(widget.spec.name, ChartRange.oneDay);
        final prevClose = real?.previousClose ?? widget.spec.previousClose;
        final value = widget.spec.computeLiveValue(prices, historyService);
        final List<int> points;
        if (real != null && real.points.length >= 2) {
          points = [
            for (final p in real.points) p.price.paise,
            if (real.points.last.price != value) value.paise,
          ];
        } else {
          points = (_history..push(value.paise)).points;
        }
        final palette = AppPalette.of(context);
        final change = value - prevClose;
        final percent = Percent.ratio(change, prevClose);
        final sign = change.paise.sign;
        final color = sign < 0 ? palette.lossText : palette.gainText;
        final arrow = sign < 0 ? '▼ ' : '▲ ';

        return InkWell(
          onTap: () {
            Haptics.light();
            IndexDetailScreen.open(context, widget.spec);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.spec.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    formatInr(value, symbol: false),
                    style: AppText.numeric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '$arrow${formatInr(change, signed: true, symbol: false)} '
                    '(${formatPercent(percent)})',
                    style: AppText.numeric.copyWith(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 22,
                  width: double.infinity,
                  child: SparklineChart(
                    points: points,
                    color: sign < 0 ? AppColors.loss : AppColors.gain,
                    strokeWidth: 1.4,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class MarketRow extends StatefulWidget {
  const MarketRow({super.key, required this.instrument});

  final Instrument instrument;

  @override
  State<MarketRow> createState() => _MarketRowState();
}

class _MarketRowState extends State<MarketRow> {
  late final SparklineHistory _history = SparklineHistory(
    seedKey: widget.instrument.symbol,
    initialValue: widget.instrument.previousClose.paise,
    capacity: 30,
  );
  MarketHistoryService? _historyService;
  bool _seededFromNetwork = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final historyService = AppScope.of(context).history;
    if (_historyService != historyService) {
      _historyService?.removeListener(_syncNetworkHistory);
      _historyService = historyService;
      _historyService?.addListener(_syncNetworkHistory);
      _syncNetworkHistory();
    }
  }

  void _syncNetworkHistory() {
    if (_seededFromNetwork) return;
    final series = _historyService?.cached(
      widget.instrument.symbol,
      ChartRange.oneDay,
    );
    if (series == null || series.points.length < 2) return;
    _seededFromNetwork = true;
    final pts = series.points;
    final step = pts.length > _history.capacity
        ? (pts.length / _history.capacity).ceil()
        : 1;
    final sampled = <int>[
      for (var i = 0; i < pts.length; i += step) pts[i].price.paise,
    ];
    if (sampled.last != pts.last.price.paise) {
      sampled.add(pts.last.price.paise);
    }
    _history.replaceAll(sampled);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _historyService?.removeListener(_syncNetworkHistory);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quote = AppScope.of(context).prices.watch(widget.instrument.symbol);
    final palette = AppPalette.of(context);

    return RepaintBoundary(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: InkWell(
          onTap: () {
            Haptics.light();
            OrderTicketScreen.open(context, widget.instrument.symbol);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: ValueListenableBuilder<Quote>(
              valueListenable: quote,
              builder: (context, q, _) {
                _history.push(q.ltp.paise);
                final sparkPositive = q.direction == PriceDirection.unchanged
                    ? q.change.paise >= 0
                    : q.direction == PriceDirection.up;
                final sparkColor =
                    sparkPositive ? AppColors.gain : AppColors.loss;

                return Row(
                  children: [
                    CompanyLogo(symbol: widget.instrument.symbol, size: 38),
                    const SizedBox(width: 11),
                  Expanded(
                    flex: 42,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.instrument.symbol,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppPalette.of(context).textPrimary,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.1,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.instrument.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppPalette.of(context).textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 56,
                    height: 26,
                    child: SparklineChart(
                      points: _history.points,
                      color: sparkColor,
                      strokeWidth: 1.5,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 34,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        PriceFlash(
                          quote: quote,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                formatInr(q.ltp, symbol: false),
                                style: AppText.numeric.copyWith(
                                  color: AppPalette.of(context).textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: ChangeBadge(
                            change: q.change,
                            percent: q.changePercent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

/// Feed state, configured rate and *measured* throughput.
class FeedStatusBar extends StatelessWidget {
  const FeedStatusBar({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final palette = AppPalette.of(context);
    final style = AppText.numeric.copyWith(
      fontSize: 11.5,
      color: palette.textSecondary,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          services.feed.status,
          services.feed.ticksPerSecondPerSymbol,
        ]),
        builder: (context, _) {
          final live = services.feed.status.value == FeedStatus.live;
          final rate = services.feed.ticksPerSecondPerSymbol.value;
          final total = rate * services.prices.symbols.length;
          return Row(
            children: [
              LiveDot(live: live),
              const SizedBox(width: 6),
              Text(
                live ? 'LIVE' : 'PAUSED',
                style: style.copyWith(
                  color: live ? palette.accent : Colors.amber,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '• ${formatRate(rate)}/s per stock • target ${formatRate(total)}/s',
                  style: style,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              const TickThroughput(),
            ],
          );
        },
      ),
    );
  }
}

String formatRate(double rate) => rate == rate.roundToDouble()
    ? rate.toInt().toString()
    : rate.toStringAsFixed(1);

/// Samples the PriceStore once a second and shows actual ticks/s applied.
class TickThroughput extends StatefulWidget {
  const TickThroughput({super.key});

  @override
  State<TickThroughput> createState() => _TickThroughputState();
}

class _TickThroughputState extends State<TickThroughput> {
  Timer? _timer;
  int _lastTotal = 0;
  int _perSecond = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null) return;
    final prices = AppScope.of(context).prices;
    _lastTotal = prices.totalTicks;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final total = prices.totalTicks;
      setState(() {
        _perSecond = total - _lastTotal;
        _lastTotal = total;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$_perSecond ticks/s',
          style: AppText.numeric.copyWith(
            color: palette.textPrimary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(width: 5),
        const _SignalBarsIcon(),
      ],
    );
  }
}

class _SignalBarsIcon extends StatelessWidget {
  const _SignalBarsIcon();

  @override
  Widget build(BuildContext context) {
    final accent = AppPalette.of(context).accent;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        _bar(5, accent),
        const SizedBox(width: 1.5),
        _bar(8, accent),
        const SizedBox(width: 1.5),
        _bar(11, accent),
      ],
    );
  }

  Widget _bar(double height, Color color) => Container(
        width: 2.5,
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(1),
        ),
      );
}
