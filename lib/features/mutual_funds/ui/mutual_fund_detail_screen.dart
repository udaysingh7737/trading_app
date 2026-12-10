import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/haptics.dart';
import '../../../core/widgets/sparkline.dart';
import '../mutual_fund.dart';

/// Fund detail screen with NAV chart, CAGR metrics, fund fundamentals,
/// user holding summary, and SIP / One-time / Redeem actions.
class MutualFundDetailScreen extends StatelessWidget {
  const MutualFundDetailScreen({super.key, required this.fund});

  final MutualFund fund;

  static Future<void> open(BuildContext context, MutualFund fund) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MutualFundDetailScreen(fund: fund),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final mf = services.mutualFunds;
    final palette = AppPalette.of(context);
    final navSpark = SparklineHistory(
      seedKey: fund.id,
      initialValue: fund.nav.paise,
      capacity: 28,
    );
    final isDayNeg = fund.dayChangePercent.isNegative;

    return Scaffold(
      appBar: AppBar(title: Text(fund.amc)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: mf,
          builder: (context, _) {
            final holding = mf.holdingOf(fund.id);
            final orders = mf.ordersFor(fund.id);

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    children: [
                      Text(
                        fund.name,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _Tag(label: 'Direct Growth', palette: palette),
                          _Tag(label: fund.category.label, palette: palette),
                          _Tag(
                            label: '${fund.rating}★ Rated',
                            palette: palette,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'NAV',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    formatInr(fund.nav),
                                    style: AppText.numeric.copyWith(
                                      color: palette.textPrimary,
                                      fontSize: 28,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '3Y CAGR',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${formatPercent(fund.cagr3y)} p.a.',
                                    style: AppText.numeric.copyWith(
                                      color: palette.gainText,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '1D NAV Change: ${formatPercent(fund.dayChangePercent)}',
                        style: AppText.numeric.copyWith(
                          color:
                              isDayNeg ? palette.lossText : palette.gainText,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        height: 120,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                        ),
                        child: SparklineChart(
                          points: navSpark.points,
                          color: AppColors.gain,
                          strokeWidth: 2.0,
                          showEndpointGlow: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: LabeledValue(
                                label: '1Y Return',
                                value: formatPercent(fund.cagr1y),
                                valueColor: palette.gainText,
                              ),
                            ),
                            Expanded(
                              child: LabeledValue(
                                label: '3Y Return',
                                value: formatPercent(fund.cagr3y),
                                valueColor: palette.gainText,
                                crossAxisAlignment: CrossAxisAlignment.center,
                              ),
                            ),
                            Expanded(
                              child: LabeledValue(
                                label: '5Y Return',
                                value: formatPercent(fund.cagr5y),
                                valueColor: palette.gainText,
                                crossAxisAlignment: CrossAxisAlignment.end,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          children: [
                            DetailRow(
                              label: 'Min. SIP',
                              value: formatInr(fund.minSip),
                            ),
                            DetailRow(
                              label: 'Min. Lumpsum',
                              value: formatInr(fund.minLumpsum),
                            ),
                            DetailRow(
                              label: 'Expense Ratio',
                              value: fund.expenseRatio,
                            ),
                            DetailRow(
                              label: 'Fund Size (AUM)',
                              value: '₹${formatQuantity(fund.aumCrores)} Cr',
                            ),
                            DetailRow(
                              label: 'Benchmark',
                              value: fund.benchmark,
                            ),
                            DetailRow(
                              label: 'Exit Load',
                              value: fund.exitLoad,
                            ),
                          ],
                        ),
                      ),
                      if (holding != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your Investment',
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: LabeledValue(
                                      label: 'Current Value',
                                      value: formatInr(
                                        holding.currentValue(fund.nav),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: LabeledValue(
                                      label: 'Invested',
                                      value: formatInr(holding.invested),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.center,
                                    ),
                                  ),
                                  Expanded(
                                    child: LabeledValue(
                                      label: 'Units',
                                      value: holding.units.toStringAsFixed(3),
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (orders.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: palette.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Recent Orders',
                                style: TextStyle(
                                  color: palette.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final o in orders.take(5))
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 5),
                                  child: Row(
                                    children: [
                                      Text(
                                        o.type.label,
                                        style: TextStyle(
                                          color: palette.accent,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${(o.unitsMilli / 1000).toStringAsFixed(3)} units @ ${formatInr(o.nav)}',
                                        style: AppText.numeric.copyWith(
                                          color: palette.textSecondary,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        formatInr(o.amount),
                                        style: AppText.numeric.copyWith(
                                          color: palette.textPrimary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                  child: Row(
                    children: [
                      if (holding != null) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _openRedeemSheet(context, holding),
                            child: const Text('Redeem'),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () =>
                              _openInvestSheet(context, isSip: false),
                          child: const Text('One-time'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gain,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () =>
                              _openInvestSheet(context, isSip: true),
                          child: const Text('Start SIP'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openInvestSheet(BuildContext context, {required bool isSip}) {
    Haptics.selection();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _InvestSheet(fund: fund, initialSip: isSip),
    );
  }

  void _openRedeemSheet(BuildContext context, MutualFundHolding holding) {
    Haptics.selection();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _RedeemSheet(fund: fund, holding: holding),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.palette});

  final String label;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: palette.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InvestSheet extends StatefulWidget {
  const _InvestSheet({required this.fund, required this.initialSip});

  final MutualFund fund;
  final bool initialSip;

  @override
  State<_InvestSheet> createState() => _InvestSheetState();
}

class _InvestSheetState extends State<_InvestSheet> {
  late bool _isSip = widget.initialSip;
  late final TextEditingController _amountCtrl = TextEditingController(
    text: ((widget.initialSip ? widget.fund.minSip : widget.fund.minLumpsum)
                .paise ~/
            100)
        .toString(),
  );
  int _sipDay = 5;
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final raw = int.tryParse(_amountCtrl.text.trim());
    if (raw == null || raw <= 0) {
      Haptics.heavy();
      setState(() => _error = 'Enter a valid amount in ₹');
      return;
    }
    final services = AppScope.of(context);
    final err = services.mutualFunds.invest(
      fund: widget.fund,
      amount: Money.rupees(raw),
      isSip: _isSip,
      sipDay: _sipDay,
    );
    if (err != null) {
      Haptics.heavy();
      setState(() => _error = err);
      return;
    }
    Haptics.medium();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isSip
              ? 'SIP of ₹$raw/month started in ${widget.fund.name}'
              : 'Invested ₹$raw in ${widget.fund.name}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final balance = AppScope.of(context).portfolio.balance;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.fund.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('Monthly SIP')),
              ButtonSegment(value: false, label: Text('One-time')),
            ],
            selected: {_isSip},
            onSelectionChanged: (s) {
              Haptics.selection();
              setState(() {
                _isSip = s.first;
                _error = null;
              });
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: _isSip ? 'Monthly SIP Amount (₹)' : 'Amount (₹)',
              prefixText: '₹ ',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final preset in const [1000, 2500, 5000, 10000])
                ActionChip(
                  label: Text('₹$preset'),
                  onPressed: () {
                    Haptics.light();
                    _amountCtrl.text = '$preset';
                    setState(() => _error = null);
                  },
                ),
            ],
          ),
          if (_isSip) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Icon(
                  LucideIcons.calendar,
                  size: 15,
                  color: palette.textSecondary,
                ),
                Text(
                  'SIP Date:',
                  style: TextStyle(color: palette.textSecondary, fontSize: 12.5),
                ),
                for (final d in const [1, 5, 10, 15])
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(d == 1 ? '1st' : '${d}th'),
                    selected: _sipDay == d,
                    onSelected: (_) => setState(() => _sipDay = d),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Wallet Balance: ${formatInr(balance)}',
            style: AppText.numeric.copyWith(
              color: palette.textSecondary,
              fontSize: 12,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(color: palette.lossText, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.gain,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _submit,
            child: Text(_isSip ? 'Confirm Monthly SIP' : 'Invest Now'),
          ),
        ],
      ),
    );
  }
}

class _RedeemSheet extends StatefulWidget {
  const _RedeemSheet({required this.fund, required this.holding});

  final MutualFund fund;
  final MutualFundHolding holding;

  @override
  State<_RedeemSheet> createState() => _RedeemSheetState();
}

class _RedeemSheetState extends State<_RedeemSheet> {
  late final Money _maxVal = widget.holding.currentValue(widget.fund.nav);
  late final TextEditingController _amountCtrl = TextEditingController(
    text: (_maxVal.paise ~/ 100).toString(),
  );
  String? _error;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _redeem() {
    final raw = double.tryParse(_amountCtrl.text.trim());
    if (raw == null || raw <= 0) {
      setState(() => _error = 'Enter a valid amount');
      return;
    }
    final err = AppScope.of(context).mutualFunds.redeem(
          fund: widget.fund,
          amount: Money.paise((raw * 100).round()),
        );
    if (err != null) {
      Haptics.heavy();
      setState(() => _error = err);
      return;
    }
    Haptics.medium();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Redeemed ₹${raw.toStringAsFixed(2)} to Wallet')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 4,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Redeem ${widget.fund.name}',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Available value: ${formatInr(_maxVal)} (${widget.holding.units.toStringAsFixed(3)} units)',
            style: AppText.numeric.copyWith(
              color: palette.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              labelText: 'Redemption Amount (₹)',
              prefixText: '₹ ',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: TextStyle(color: palette.lossText, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _redeem,
            child: const Text('Redeem to Wallet'),
          ),
        ],
      ),
    );
  }
}
