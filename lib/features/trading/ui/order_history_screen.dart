import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/company_logo.dart';
import '../wallet_transaction.dart';
import 'transaction_detail_sheet.dart';
import 'wallet_top_up_sheet.dart';

enum _LedgerFilter {
  all('All'),
  orders('Orders'),
  deposits('Top-Ups');

  const _LedgerFilter(this.label);
  final String label;
}

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const OrderHistoryScreen()),
      );

  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  _LedgerFilter _filter = _LedgerFilter.all;

  @override
  Widget build(BuildContext context) {
    final portfolio = AppScope.of(context).portfolio;
    final palette = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions & orders'),
        actions: [
          TextButton.icon(
            onPressed: () => WalletTopUpSheet.show(context),
            icon: Icon(LucideIcons.plus, size: 17, color: palette.accent),
            label: Text(
              'Top up',
              style: TextStyle(
                color: palette.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: portfolio,
        builder: (context, _) {
          final all = portfolio.transactions;
          final filtered = switch (_filter) {
            _LedgerFilter.all => all,
            _LedgerFilter.orders => all
                .where((t) => t.type != WalletTransactionType.deposit)
                .toList(),
            _LedgerFilter.deposits => all
                .where((t) => t.type == WalletTransactionType.deposit)
                .toList(),
          };

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: [
                    for (final f in _LedgerFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          showCheckmark: false,
                          label: Text(f.label),
                          selected: _filter == f,
                          selectedColor:
                              AppColors.accentGlow.withValues(alpha: 0.2),
                          backgroundColor: palette.surface,
                          side: BorderSide(
                            color: _filter == f
                                ? palette.accent.withValues(alpha: 0.45)
                                : palette.border,
                          ),
                          labelStyle: TextStyle(
                            color: _filter == f
                                ? palette.accent
                                : palette.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => setState(() => _filter = f),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyState(
                        icon: LucideIcons.receipt,
                        title: 'No transactions yet',
                        message:
                            'Executed orders and wallet top-ups will appear here.',
                        action: FilledButton.icon(
                          onPressed: () => WalletTopUpSheet.show(context),
                          icon: const Icon(LucideIcons.plus, size: 18),
                          label: const Text('Top up wallet'),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, i) => _TransactionTile(
                          transaction: filtered[i],
                          onTap: () => TransactionDetailSheet.showTransaction(
                            context,
                            filtered[i],
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({
    required this.transaction,
    required this.onTap,
  });

  final WalletTransaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final tx = transaction;
    final badgeColor = switch (tx.type) {
      WalletTransactionType.deposit => AppColors.accentGlow,
      WalletTransactionType.buy => AppColors.gain,
      WalletTransactionType.sell => AppColors.loss,
    };
    final realized = tx.realizedPnl;
    final credit = tx.isCredit;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            if (tx.symbol != null)
              CompanyLogo(symbol: tx.symbol!, size: 36)
            else
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.accentGlow.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.wallet,
                  size: 18,
                  color: palette.accent,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          tx.type.label.toUpperCase(),
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          tx.symbol ?? 'Wallet Deposit',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tx.quantity != null && tx.unitPrice != null
                        ? '${formatQuantity(tx.quantity!)} shares @ ${formatInr(tx.unitPrice!)}'
                        : tx.method,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.numeric.copyWith(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              flex: 5,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${credit ? '+' : '-'}${formatInr(tx.amount)}',
                      style: AppText.numeric.copyWith(
                        color: credit ? palette.gainText : palette.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (realized != null)
                      Text(
                        'P&L ${formatInr(realized, signed: true)}',
                        style: AppText.numeric.copyWith(
                          color: realized.isNegative
                              ? palette.lossText
                              : palette.gainText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    Text(
                      formatDateTime(tx.timestamp),
                      style: AppText.numeric.copyWith(
                        color: palette.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
