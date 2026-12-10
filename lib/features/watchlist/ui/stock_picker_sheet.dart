import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/company_logo.dart';
import '../../../core/widgets/haptics.dart';
import '../../../market/instrument.dart';
import '../../../market/quote.dart';

/// Shows all 10 instruments with checkboxes; toggling adds/removes the stock
/// from the watchlist immediately (and persists).
class StockPickerSheet extends StatelessWidget {
  const StockPickerSheet({super.key, required this.watchlistId});

  final String watchlistId;

  static Future<void> show(BuildContext context, String watchlistId) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => StockPickerSheet(watchlistId: watchlistId),
      );

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).watchlists;
    final theme = Theme.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final watchlist = controller.byId(watchlistId);
        if (watchlist == null) return const SizedBox.shrink();
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Add to ${watchlist.name}',
                          style: theme.textTheme.titleLarge,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        '${watchlist.symbols.length}/${Instruments.all.length}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final instrument in Instruments.all)
                        CheckboxListTile(
                          secondary: CompanyLogo(symbol: instrument.symbol, size: 32),
                          value: watchlist.contains(instrument.symbol),
                          onChanged: (checked) {
                            Haptics.selection();
                            if (checked == true) {
                              controller.addSymbol(watchlistId, instrument.symbol);
                            } else {
                              controller.removeSymbol(watchlistId, instrument.symbol);
                            }
                          },
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  instrument.symbol,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              _PickerPrice(symbol: instrument.symbol),
                            ],
                          ),
                          subtitle: Text(instrument.name),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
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

class _PickerPrice extends StatelessWidget {
  const _PickerPrice({required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<Quote>(
      valueListenable: AppScope.of(context).prices.watch(symbol),
      builder: (context, q, _) => Text(
        '${formatInr(q.ltp)}  ${formatPercent(q.changePercent)}',
        style: AppText.numeric.merge(theme.textTheme.bodySmall).copyWith(
              color: AppColors.forSign(q.change.paise.sign),
            ),
      ),
    );
  }
}
