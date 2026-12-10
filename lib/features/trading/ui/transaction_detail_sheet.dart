import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/company_logo.dart';
import '../order.dart';
import '../wallet_transaction.dart';
import 'charges_breakdown_card.dart';
import 'order_ticket_screen.dart';

/// Rich INDmoney-style receipt sheet for any order or wallet top-up.
class TransactionDetailSheet extends StatelessWidget {
  const TransactionDetailSheet({super.key, required this.transaction});

  final WalletTransaction transaction;

  static Future<void> showTransaction(
    BuildContext context,
    WalletTransaction transaction,
  ) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => TransactionDetailSheet(transaction: transaction),
      );

  static Future<void> showOrder(
    BuildContext context,
    Order order,
  ) {
    final before = order.side == OrderSide.buy
        ? order.balanceAfter + order.value
        : order.balanceAfter - order.value;
    return showTransaction(
      context,
      WalletTransaction.fromOrder(order, before),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final tx = transaction;
    final credit = tx.isCredit;
    final accentColor = tx.type == WalletTransactionType.deposit
        ? palette.gainText
        : (tx.type == WalletTransactionType.buy
            ? palette.textPrimary
            : palette.gainText);
    final signPrefix = credit ? '+' : '-';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (tx.symbol != null)
              CompanyLogo(symbol: tx.symbol!, size: 46)
            else
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.accentGlow.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.wallet,
                  size: 20,
                  color: palette.accent,
                ),
              ),
            const SizedBox(height: 12),
            Text(
              tx.symbol == null ? tx.type.label : '${tx.type.label} · ${tx.symbol}',
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$signPrefix${formatInr(tx.amount)}',
              style: AppText.numeric.copyWith(
                color: accentColor,
                fontSize: 30,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.gain.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.circleCheck, size: 14, color: palette.gainText),
                  const SizedBox(width: 5),
                  Text(
                    'Completed',
                    style: TextStyle(
                      color: palette.gainText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                children: [
                  DetailRow(label: 'Transaction ID', value: tx.id),
                  if (tx.orderId != null)
                    DetailRow(label: 'Order ID', value: tx.orderId!),
                  DetailRow(label: 'Type', value: tx.type.label),
                  DetailRow(label: 'Mode', value: tx.method),
                  DetailRow(
                    label: 'Date & time',
                    value: formatDateTime(tx.timestamp),
                  ),
                ],
              ),
            ),
            if (tx.symbol != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  children: [
                    DetailRow(label: 'Stock', value: tx.symbol!),
                    if (tx.quantity != null)
                      DetailRow(
                        label: 'Quantity',
                        value: '${formatQuantity(tx.quantity!)} shares',
                      ),
                    if (tx.unitPrice != null)
                      DetailRow(
                        label: 'Executed price (LTP)',
                        value: formatInr(tx.unitPrice!),
                      ),
                    DetailRow(
                      label: 'Order value',
                      value: formatInr(tx.amount),
                      emphasize: true,
                    ),
                    if (tx.realizedPnl != null)
                      DetailRow(
                        label: 'Realised P&L',
                        value: formatInr(tx.realizedPnl!, signed: true),
                        valueColor: tx.realizedPnl!.isNegative
                            ? palette.lossText
                            : palette.gainText,
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border),
              ),
              child: Column(
                children: [
                  DetailRow(
                    label: 'Balance before',
                    value: formatInr(tx.balanceBefore),
                  ),
                  DetailRow(
                    label: 'Balance after',
                    value: formatInr(tx.balanceAfter),
                    emphasize: true,
                  ),
                ],
              ),
            ),
            if (tx.charges != null) ...[
              const SizedBox(height: 12),
              ChargesBreakdownCard(
                charges: tx.charges!,
                initiallyExpanded: true,
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ),
                if (tx.symbol != null) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.accentGlow,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(46),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        OrderTicketScreen.open(context, tx.symbol!);
                      },
                      child: Text('Trade ${tx.symbol}'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
