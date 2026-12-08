import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../market/quote.dart';
import '../../trading/holding.dart';
import '../../trading/ui/order_ticket_screen.dart';

/// One position: symbol, qty, avg cost, LTP, invested, current value, P&L.
/// Rebuilds only when its own symbol ticks.
class HoldingRow extends StatelessWidget {
  const HoldingRow({super.key, required this.holding});

  final Holding holding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quote = AppScope.of(context).prices.watch(holding.symbol);
    final muted = AppText.numeric.merge(theme.textTheme.bodySmall).copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );

    return RepaintBoundary(
      child: InkWell(
        onTap: () => OrderTicketScreen.open(context, holding.symbol),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: ValueListenableBuilder<Quote>(
            valueListenable: quote,
            builder: (context, q, _) {
              final ltp = q.ltp;
              final pnl = holding.pnl(ltp);
              final pnlColor = AppColors.forSign(pnl.paise.sign);
              return Column(
                children: [
                  Row(
                    children: [
                      Text(
                        holding.symbol,
                        style: theme.textTheme.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${formatQuantity(holding.quantity)} '
                        '${holding.quantity == 1 ? 'share' : 'shares'}',
                        style: muted,
                      ),
                      const Spacer(),
                      Text(
                        formatInr(pnl, signed: true),
                        style: AppText.numeric
                            .merge(theme.textTheme.titleSmall)
                            .copyWith(
                              color: pnlColor,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text('Avg ${formatInr(holding.averagePrice)}', style: muted),
                      const SizedBox(width: 8),
                      PriceFlash(
                        quote: quote,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Text(
                            'LTP ${formatInr(ltp)}',
                            style: AppText.numeric
                                .merge(theme.textTheme.bodySmall)
                                .copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        formatPercent(holding.pnlPercent(ltp)),
                        style: AppText.numeric
                            .merge(theme.textTheme.bodySmall)
                            .copyWith(color: pnlColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Text(
                        'Invested ${formatInr(holding.invested)}',
                        style: muted,
                      ),
                      const Spacer(),
                      Text(
                        'Value ${formatInr(holding.currentValue(ltp))}',
                        style: muted,
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
