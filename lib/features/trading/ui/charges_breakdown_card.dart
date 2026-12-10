import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../order.dart';
import '../trade_charges.dart';

/// Expandable breakdown of brokerage, taxes and statutory exchange charges,
/// highlighting the 3-Month Zero Brokerage offer.
class ChargesBreakdownCard extends StatefulWidget {
  const ChargesBreakdownCard({
    super.key,
    required this.charges,
    this.initiallyExpanded = false,
    this.promoDaysLeft,
  });

  final TradeCharges charges;
  final bool initiallyExpanded;
  final int? promoDaysLeft;

  @override
  State<ChargesBreakdownCard> createState() => _ChargesBreakdownCardState();
}

class _ChargesBreakdownCardState extends State<ChargesBreakdownCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final c = widget.charges;
    final zero = c.zeroBrokerageApplied;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Brokerage & charges',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (zero) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentGlow.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              '0% BROKERAGE',
                              style: TextStyle(
                                color: palette.accent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatInr(c.total),
                    style: AppText.numeric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _expanded
                        ? LucideIcons.chevronUp
                        : LucideIcons.chevronDown,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (zero && c.brokerageSaved.isPositive) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.accentGlow.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: palette.accent.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.badgePercent,
                    size: 14,
                    color: palette.accent,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      widget.promoDaysLeft != null
                          ? '3-Month Zero Brokerage (${widget.promoDaysLeft}d left) · Saved ${formatInr(c.brokerageSaved)}'
                          : '3-Month Zero Brokerage · Saved ${formatInr(c.brokerageSaved)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.numeric.copyWith(
                        color: palette.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_expanded) ...[
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 6),
            _BrokerageRow(charges: c, palette: palette),
            DetailRow(
              label: 'STT (0.1% Buy & Sell)',
              value: formatInr(c.stt),
            ),
            DetailRow(
              label: 'NSE Txn Charges (0.00297%)',
              value: formatInr(c.nseCharges),
            ),
            DetailRow(
              label: c.side == OrderSide.buy
                  ? 'Stamp Duty (0.015% Buy)'
                  : 'Stamp Duty (Buy only)',
              value: formatInr(c.stampDuty),
            ),
            DetailRow(
              label: 'SEBI Charges (0.0001%)',
              value: formatInr(c.sebiCharges),
            ),
            DetailRow(
              label: 'IPFT Charges (0.0001%)',
              value: formatInr(c.ipftCharges),
            ),
            DetailRow(
              label: 'GST (18% on brokerage & fees)',
              value: formatInr(c.gst),
            ),
            const Divider(),
            DetailRow(
              label: 'Total charges & taxes',
              value: formatInr(c.total),
              emphasize: true,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => PricingScheduleSheet.show(context),
                child: Text(
                  'View pricing schedule',
                  style: TextStyle(
                    color: palette.accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BrokerageRow extends StatelessWidget {
  const _BrokerageRow({required this.charges, required this.palette});

  final TradeCharges charges;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Brokerage (0.03% or ₹20)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.textSecondary,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (charges.zeroBrokerageApplied &&
              charges.standardBrokerage.isPositive) ...[
            Text(
              formatInr(charges.standardBrokerage),
              style: AppText.numeric.copyWith(
                color: palette.textSecondary,
                fontSize: 12.5,
                decoration: TextDecoration.lineThrough,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            formatInr(charges.brokerage),
            style: AppText.numeric.copyWith(
              color: charges.zeroBrokerageApplied
                  ? palette.gainText
                  : palette.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Full NSE Cash / Equity Delivery fee schedule + 3-Month Zero Brokerage offer.
class PricingScheduleSheet extends StatelessWidget {
  const PricingScheduleSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const PricingScheduleSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings;
    final portfolio = services.portfolio;
    final palette = AppPalette.of(context);

    const rows = [
      ('Brokerage', '0.03% or ₹20 (whichever is lower)', 'Buy · Sell'),
      ('Securities Transaction Tax (STT)', '0.1%', 'Buy · Sell'),
      ('NSE Transaction Charges', '0.00297%', 'Buy · Sell'),
      ('BSE Transaction Charges', '0.00375%', 'Buy · Sell'),
      ('Stamp Duty', '0.015%', 'Buy only'),
      ('SEBI Charges', '0.0001%', 'Buy · Sell'),
      ('IPFT Charges', '0.0001%', 'Buy · Sell'),
      ('GST', '18% on brokerage & exchange fees', 'Buy · Sell'),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: ListenableBuilder(
          listenable: Listenable.merge([settings, portfolio]),
          builder: (context, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cash / Equity Delivery Pricing',
                style: TextStyle(
                  color: palette.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.accentGlow.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: palette.accent.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      LucideIcons.badgePercent,
                      color: palette.accent,
                      size: 26,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            settings.isZeroBrokerageActive
                                ? '3-Month Zero Brokerage Active'
                                : 'Standard Equity Brokerage Active',
                            style: TextStyle(
                              color: palette.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${settings.zeroBrokerageDaysLeft} days remaining · '
                            'Total brokerage saved: ${formatInr(portfolio.totalBrokerageSaved)}',
                            style: AppText.numeric.copyWith(
                              color: palette.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      if (i > 0) const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    rows[i].$1,
                                    style: TextStyle(
                                      color: palette.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    rows[i].$3,
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              flex: 4,
                              child: Text(
                                rows[i].$2,
                                textAlign: TextAlign.end,
                                style: AppText.numeric.copyWith(
                                  color: i == 0 && settings.isZeroBrokerageActive
                                      ? palette.accent
                                      : palette.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentGlow,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
