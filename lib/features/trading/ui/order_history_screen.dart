import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../order.dart';

class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const OrderHistoryScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final portfolio = AppScope.of(context).portfolio;
    return Scaffold(
      appBar: AppBar(title: const Text('Order history')),
      body: ListenableBuilder(
        listenable: portfolio,
        builder: (context, _) {
          final orders = portfolio.orders;
          if (orders.isEmpty) {
            return const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'Orders you place will appear here.',
            );
          }
          return ListView.separated(
            itemCount: orders.length,
            separatorBuilder: (_, __) => const Divider(),
            itemBuilder: (context, i) => _OrderTile(order: orders[i]),
          );
        },
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = order.side == OrderSide.buy ? AppColors.gain : AppColors.loss;
    final realized = order.realizedPnl;
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 44,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              order.side.label.toUpperCase(),
              textAlign: TextAlign.center,
              style: theme.textTheme.labelSmall
                  ?.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  order.symbol,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '${formatQuantity(order.quantity)} @ ${formatInr(order.price)}',
                  style: AppText.numeric.merge(muted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatInr(order.value),
                style: AppText.numeric.merge(theme.textTheme.bodyMedium),
              ),
              if (realized != null)
                Text(
                  'P&L ${formatInr(realized, signed: true)}',
                  style: AppText.numeric.merge(theme.textTheme.bodySmall).copyWith(
                        color: AppColors.forSign(realized.paise.sign),
                      ),
                ),
              Text(formatDateTime(order.executedAt), style: muted),
            ],
          ),
        ],
      ),
    );
  }
}
