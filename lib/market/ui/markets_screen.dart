import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/app_services.dart';
import '../../app/theme.dart';
import '../../core/money/inr_format.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/price_flash.dart';
import '../../features/trading/ui/order_ticket_screen.dart';
import '../instrument.dart';
import '../market_feed.dart';
import '../quote.dart';
import 'feed_settings_sheet.dart';

/// Live overview of all instruments.
///
/// The screen itself never rebuilds on ticks: each [MarketRow] listens to
/// exactly one symbol's quote, and sits behind a [RepaintBoundary] so a flash
/// repaints only that row.
class MarketsScreen extends StatelessWidget {
  const MarketsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: [
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => FeedSettingsSheet.show(context),
          ),
        ],
      ),
      body: Column(
        children: [
          const FeedStatusBar(),
          const _ColumnHeader(),
          const Divider(),
          Expanded(
            child: ListView.separated(
              itemCount: Instruments.all.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, index) {
                final instrument = Instruments.all[index];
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

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          letterSpacing: 0.6,
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('SYMBOL', style: style)),
          Expanded(
            flex: 4,
            child: Text('LTP · H / L', style: style, textAlign: TextAlign.end),
          ),
          Expanded(
            flex: 4,
            child: Text('CHG (CHG%)', style: style, textAlign: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

class MarketRow extends StatelessWidget {
  const MarketRow({super.key, required this.instrument});

  final Instrument instrument;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quote = AppScope.of(context).prices.watch(instrument.symbol);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return RepaintBoundary(
      child: InkWell(
        onTap: () => OrderTicketScreen.open(context, instrument.symbol),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      instrument.symbol,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      instrument.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ),
              Expanded(
                flex: 4,
                child: ValueListenableBuilder<Quote>(
                  valueListenable: quote,
                  builder: (context, q, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      PriceFlash(
                        quote: quote,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            formatInr(q.ltp, symbol: false),
                            style: AppText.numeric
                                .merge(theme.textTheme.titleSmall)
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      Text(
                        '${formatInr(q.high, symbol: false)} / '
                        '${formatInr(q.low, symbol: false)}',
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        softWrap: false,
                        style: AppText.numeric.merge(muted),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                flex: 4,
                child: ValueListenableBuilder<Quote>(
                  valueListenable: quote,
                  builder: (context, q, _) => ChangeText(
                    change: q.change,
                    percent: q.changePercent,
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ],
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
    final theme = Theme.of(context);
    final style = AppText.numeric.merge(theme.textTheme.labelMedium);

    return Container(
      width: double.infinity,
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
              Icon(
                Icons.circle,
                size: 10,
                color: live ? AppColors.gain : Colors.amber,
              ),
              const SizedBox(width: 6),
              Text(live ? 'LIVE' : 'PAUSED', style: style),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${formatRate(rate)}/s per stock · target ${formatRate(total)}/s',
                  style: style.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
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
    return Text(
      '$_perSecond ticks/s',
      style: AppText.numeric
          .merge(Theme.of(context).textTheme.labelMedium)
          .copyWith(fontWeight: FontWeight.w700),
    );
  }
}
