import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../order.dart';
import 'charges_breakdown_card.dart';

class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sideColor =
        order.side == OrderSide.buy ? AppColors.gain : AppColors.loss;
    final realized = order.realizedPnl;

    return Scaffold(
      appBar: AppBar(title: const Text('Order confirmation')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(
                    LucideIcons.circleCheck,
                    size: 68,
                    color: AppColors.gain,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '${order.side.label} order executed',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${formatQuantity(order.quantity)} × ${order.symbol} '
                    '@ ${formatInr(order.price)}',
                    textAlign: TextAlign.center,
                    style: AppText.numeric.merge(theme.textTheme.titleMedium),
                  ),
                  const SizedBox(height: 24),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Column(
                        children: [
                          DetailRow(label: 'Order ID', value: order.id),
                          DetailRow(
                            label: 'Side',
                            value: order.side.label.toUpperCase(),
                            valueColor: sideColor,
                          ),
                          DetailRow(label: 'Symbol', value: order.symbol),
                          DetailRow(
                            label: 'Quantity',
                            value: formatQuantity(order.quantity),
                          ),
                          DetailRow(
                            label: 'Executed price (LTP)',
                            value: formatInr(order.price),
                          ),
                          DetailRow(
                            label: 'Order value',
                            value: formatInr(order.value),
                            emphasize: true,
                          ),
                          if (realized != null)
                            DetailRow(
                              label: 'Realised P&L',
                              value: formatInr(realized, signed: true),
                              valueColor: AppColors.forSign(realized.paise.sign),
                            ),
                          const Divider(),
                          DetailRow(
                            label: 'Wallet balance',
                            value: formatInr(order.balanceAfter),
                          ),
                          DetailRow(
                            label: 'Executed at',
                            value: formatDateTime(order.executedAt),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (order.charges != null) ...[
                    const SizedBox(height: 14),
                    ChargesBreakdownCard(
                      charges: order.charges!,
                      initiallyExpanded: true,
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: () {
                        AppScope.of(context).currentTab.value =
                            HomeTab.holdings;
                        Navigator.of(context).popUntil((r) => r.isFirst);
                      },
                      child: const Text('View holdings'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
