import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../market/instrument.dart';
import '../../../market/quote.dart';
import '../../trading/ui/order_ticket_screen.dart';

/// One stock in a watchlist: symbol, LTP (flashing), change and change %.
///
/// Binds to `PriceStore.watch(symbol)` — the same notifier every other
/// screen uses — so the same stock shows identical prices in every list.
/// When the row is removed its listeners are disposed with it.
class WatchlistRow extends StatelessWidget {
  const WatchlistRow({
    super.key,
    required this.watchlistId,
    required this.watchlistName,
    required this.symbol,
    required this.index,
  });

  final String watchlistId;
  final String watchlistName;
  final String symbol;
  final int index;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final theme = Theme.of(context);
    final quote = services.prices.watch(symbol);
    final name = Instruments.bySymbol(symbol)?.name ?? '';
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Dismissible(
      key: ValueKey('dismiss/$watchlistId/$symbol'),
      direction: DismissDirection.endToStart,
      background: Container(
        color: AppColors.loss,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      onDismissed: (_) => _remove(context, services),
      child: Material(
        color: AppColors.background,
        child: InkWell(
          onTap: () => OrderTicketScreen.open(context, symbol),
          child: RepaintBoundary(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 0, 10),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          symbol,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: muted,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 6,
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
                                formatInr(q.ltp),
                                style: AppText.numeric
                                    .merge(theme.textTheme.titleSmall)
                                    .copyWith(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          ChangeText(
                            change: q.change,
                            percent: q.changePercent,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Icon(
                        Icons.drag_handle,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _remove(BuildContext context, AppServices services) {
    // Capture before removal: this row's context is gone afterwards.
    final messenger = ScaffoldMessenger.of(context);
    final controller = services.watchlists;
    final removedAt = controller.removeSymbol(watchlistId, symbol);
    if (removedAt < 0) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Removed $symbol from $watchlistName'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () =>
                controller.insertSymbol(watchlistId, symbol, removedAt),
          ),
        ),
      );
  }
}
