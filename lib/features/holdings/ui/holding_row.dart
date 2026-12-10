import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/company_logo.dart';
import '../../../core/widgets/haptics.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../core/widgets/sparkline.dart';
import '../../../market/instrument.dart';
import '../../../market/market_history_service.dart';
import '../../../market/quote.dart';
import '../../trading/holding.dart';
import '../../trading/ui/order_ticket_screen.dart';

/// Card-style holding position matching the dark trading portfolio UI:
/// logo, symbol, qty, live sparkline, P&L & %, Avg | LTP, Invested | Value.
/// Rebuilds only when its own symbol ticks.
class HoldingRow extends StatefulWidget {
  const HoldingRow({super.key, required this.holding});

  final Holding holding;

  @override
  State<HoldingRow> createState() => _HoldingRowState();
}

class _HoldingRowState extends State<HoldingRow> {
  late SparklineHistory _history;
  MarketHistoryService? _historyService;
  bool _seededFromNetwork = false;

  @override
  void initState() {
    super.initState();
    _initHistory();
  }

  @override
  void didUpdateWidget(HoldingRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holding.symbol != widget.holding.symbol) {
      _seededFromNetwork = false;
      _initHistory();
      _syncNetworkHistory();
    }
  }

  void _initHistory() {
    final prev =
        Instruments.bySymbol(widget.holding.symbol)?.previousClose.paise ??
            widget.holding.averagePrice.paise;
    _history = SparklineHistory(
      seedKey: widget.holding.symbol,
      initialValue: prev,
      capacity: 28,
    );
  }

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
      widget.holding.symbol,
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
    final palette = AppPalette.of(context);
    final quote = AppScope.of(context).prices.watch(widget.holding.symbol);
    final muted = AppText.numeric.copyWith(
      color: palette.textSecondary,
      fontSize: 12,
    );

    return RepaintBoundary(
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            Haptics.light();
            OrderTicketScreen.open(context, widget.holding.symbol);
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: ValueListenableBuilder<Quote>(
              valueListenable: quote,
              builder: (context, q, _) {
                final ltp = q.ltp;
                _history.push(ltp.paise);
                final pnl = widget.holding.pnl(ltp);
                final pnlPct = widget.holding.pnlPercent(ltp);
                final sign = pnl.paise.sign;
                final pnlColor = sign == 0
                    ? palette.textSecondary
                    : (sign < 0 ? palette.lossText : palette.gainText);
                final badgeBg = AppColors.forSign(sign);
                final sparkColor =
                    sign < 0 ? AppColors.loss : AppColors.gain;
                final arrow = sign > 0 ? '▲ ' : (sign < 0 ? '▼ ' : '');

                return Column(
                  children: [
                    Row(
                      children: [
                        CompanyLogo(symbol: widget.holding.symbol, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.holding.symbol,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${formatQuantity(widget.holding.quantity)} '
                                '${widget.holding.quantity == 1 ? 'share' : 'shares'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 64,
                          height: 28,
                          child: SparklineChart(
                            points: _history.points,
                            color: sparkColor,
                            strokeWidth: 1.5,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatInr(pnl, signed: true),
                              style: AppText.numeric.copyWith(
                                color: pnlColor,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeBg.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$arrow${formatPercent(pnlPct)}',
                                style: AppText.numeric.copyWith(
                                  color: pnlColor,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Avg. ${formatInr(widget.holding.averagePrice)}',
                              style: muted,
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '|',
                                style: TextStyle(color: palette.border),
                              ),
                            ),
                            PriceFlash(
                              quote: quote,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: Text(
                                  'LTP ${formatInr(ltp)}',
                                  style: AppText.numeric.copyWith(
                                    color: palette.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Divider(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Invested ${formatInr(widget.holding.invested)}',
                              style: muted,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              'Value ${formatInr(widget.holding.currentValue(ltp))}',
                              style: muted,
                            ),
                          ),
                        ),
                      ],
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
