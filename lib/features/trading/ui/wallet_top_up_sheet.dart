import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/haptics.dart';
import '../../notifications/notification_item.dart';

/// Bottom sheet to add simulated funds to the trading wallet.
class WalletTopUpSheet extends StatefulWidget {
  const WalletTopUpSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => const WalletTopUpSheet(),
      );

  @override
  State<WalletTopUpSheet> createState() => _WalletTopUpSheetState();
}

class _WalletTopUpSheetState extends State<WalletTopUpSheet> {
  static const _presets = [10000, 25000, 50000, 100000];
  static const _methods = ['UPI • Instant', 'NetBanking', 'IMPS Transfer'];

  final TextEditingController _amount = TextEditingController(text: '25000');
  String _method = _methods.first;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Money? _parsedAmount() {
    final raw = _amount.text.replaceAll(',', '').trim();
    if (raw.isEmpty) return null;
    final rupees = int.tryParse(raw);
    if (rupees == null || rupees <= 0) return null;
    return Money.rupees(rupees);
  }

  String? _validate(String text) {
    final raw = text.replaceAll(',', '').trim();
    if (raw.isEmpty) return 'Enter an amount in ₹';
    final rupees = int.tryParse(raw);
    if (rupees == null) return 'Enter a whole rupee amount';
    if (rupees <= 0) return 'Amount must be greater than ₹0';
    final money = Money.rupees(rupees);
    if (money > const Money.rupees(5000000)) return 'Max ₹50,00,000 per top-up';
    return null;
  }

  void _selectPreset(int rupees) {
    Haptics.selection();
    _amount.value = TextEditingValue(
      text: '$rupees',
      selection: TextSelection.collapsed(offset: '$rupees'.length),
    );
    setState(() => _error = null);
  }

  void _submit() {
    final err = _validate(_amount.text);
    if (err != null) {
      Haptics.heavy();
      setState(() => _error = err);
      return;
    }
    final amount = _parsedAmount()!;
    final services = AppScope.of(context);
    final result = services.portfolio.topUp(amount: amount, method: _method);
    if (result != null) {
      Haptics.heavy();
      setState(() => _error = result);
      return;
    }
    Haptics.medium();
    services.alerts.recordActivity(
      source: NotificationSource.wallet,
      title: 'Wallet credited ${formatInr(amount)}',
      body: 'Added via $_method. Available cash: '
          '${formatInr(services.portfolio.balance)}.',
      price: amount,
      fireOsNotification: services.settings.alertsEnabled,
    );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(content: Text('Added ${formatInr(amount)} to wallet')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final portfolio = AppScope.of(context).portfolio;
    final current = portfolio.balance;
    final parsed = _parsedAmount();
    final after = parsed == null ? current : current + parsed;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add funds to wallet',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentGlow.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Simulated',
                      style: TextStyle(
                        color: palette.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(7),
                ],
                style: AppText.numeric.copyWith(
                  color: palette.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
                onChanged: (v) => setState(() => _error = _validate(v)),
                decoration: InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixText: '₹ ',
                  errorText: _error,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final preset in _presets)
                    ActionChip(
                      label: Text(
                        '+₹${groupIndian(preset)}',
                        style: AppText.numeric.copyWith(
                          color: palette.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: palette.surfaceElevated,
                      side: BorderSide(color: palette.border),
                      onPressed: () => _selectPreset(preset),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Payment method',
                style: TextStyle(
                  color: palette.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in _methods)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text(m),
                      selected: _method == m,
                      selectedColor: AppColors.accentGlow.withValues(alpha: 0.2),
                      backgroundColor: palette.surfaceElevated,
                      side: BorderSide(
                        color: _method == m
                            ? palette.accent.withValues(alpha: 0.5)
                            : palette.border,
                      ),
                      labelStyle: TextStyle(
                        color: _method == m
                            ? palette.accent
                            : palette.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _method = m),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Column(
                  children: [
                    DetailRow(
                      label: 'Current wallet balance',
                      value: formatInr(current),
                    ),
                    DetailRow(
                      label: 'Balance after top-up',
                      value: formatInr(after),
                      valueColor: palette.gainText,
                      emphasize: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentGlow,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(26),
                  ),
                ),
                onPressed: _error == null && parsed != null ? _submit : null,
                child: Text(
                  parsed == null
                      ? 'Add funds'
                      : 'Add ${formatInr(parsed)} to Wallet',
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
