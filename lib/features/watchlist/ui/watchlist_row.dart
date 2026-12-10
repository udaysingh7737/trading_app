import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/company_logo.dart';
import '../../../core/widgets/haptics.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../core/widgets/sparkline.dart';
import '../../../market/instrument.dart';
import '../../../market/quote.dart';
import '../../trading/ui/order_ticket_screen.dart';

/// One stock in a watchlist: symbol, sparkline, LTP (flashing), change pill.
///
/// Binds to `PriceStore.watch(symbol)` — the same notifier every other
/// screen uses — so the same stock shows identical prices in every list.
/// When the row is removed its listeners are disposed with it.
class WatchlistRow extends StatefulWidget {
  const WatchlistRow({
    super.key,
    required this.watchlistId,
    required this.watchlistName,
    required this.symbol,
    required this.index,
    this.showDragHandle = true,
  });

  final String watchlistId;
  final String watchlistName;
  final String symbol;
  final int index;
  final bool showDragHandle;

  @override
  State<WatchlistRow> createState() => _WatchlistRowState();
}

class _WatchlistRowState extends State<WatchlistRow> {
  late SparklineHistory _history;

  @override
  void initState() {
    super.initState();
    _initHistory();
  }

  @override
  void didUpdateWidget(WatchlistRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.symbol != widget.symbol) {
      _initHistory();
    }
  }

  void _initHistory() {
    final prev = Instruments.bySymbol(widget.symbol)?.previousClose.paise ?? 10000;
    _history = SparklineHistory(
      seedKey: widget.symbol,
      initialValue: prev,
      capacity: 24,
    );
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final palette = AppPalette.of(context);
    final quote = services.prices.watch(widget.symbol);
    final name = Instruments.bySymbol(widget.symbol)?.name ?? '';

    return Dismissible(
      key: ValueKey('dismiss/${widget.watchlistId}/${widget.symbol}'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.loss,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(LucideIcons.trash, color: Colors.white),
      ),
      onDismissed: (_) => _remove(context, services),
      child: Material(
        color: palette.background,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: palette.border)),
          ),
          child: InkWell(
            onTap: () {
              Haptics.light();
              OrderTicketScreen.open(context, widget.symbol);
            },
            child: RepaintBoundary(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 11, 4, 11),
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
                        CompanyLogo(symbol: widget.symbol, size: 32),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 42,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.symbol,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                name,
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
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 50,
                          height: 24,
                          child: SparklineChart(
                            points: _history.points,
                            color: sparkColor,
                            strokeWidth: 1.4,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 40,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              PriceFlash(
                                quote: quote,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                      child: Text(
                                        formatInr(q.ltp),
                                        style: AppText.numeric.copyWith(
                                          color: q.change.isNegative
                                              ? palette.lossText
                                              : palette.gainText,
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 3),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${formatInr(q.change, signed: true, symbol: false)} '
                                    '(${formatPercent(q.changePercent)})',
                                    style: AppText.numeric.copyWith(
                                      color: palette.textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (widget.showDragHandle)
                          ReorderableDragStartListener(
                          index: widget.index,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Icon(
                              LucideIcons.gripHorizontal,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _remove(BuildContext context, AppServices services) {
    Haptics.medium();
    // Capture before removal: this row's context is gone afterwards.
    final messenger = ScaffoldMessenger.of(context);
    final controller = services.watchlists;
    final removedAt =
        controller.removeSymbol(widget.watchlistId, widget.symbol);
    if (removedAt < 0) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Removed ${widget.symbol} from ${widget.watchlistName}',
          ),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => controller.insertSymbol(
              widget.watchlistId,
              widget.symbol,
              removedAt,
            ),
          ),
        ),
      );
  }
}
