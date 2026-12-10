import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/company_logo.dart';
import '../../../core/widgets/haptics.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../market/instrument.dart';
import '../../../market/quote.dart';
import '../../notifications/notification_item.dart';
import '../order.dart';
import '../order_rules.dart';
import '../portfolio_controller.dart';
import '../trade_charges.dart';
import 'charges_breakdown_card.dart';
import 'order_confirmation_screen.dart';
import 'wallet_top_up_sheet.dart';

/// Dedicated INDmoney-style Buy / Sell order placement screen launched from
/// the Stock Detail page.
class PlaceOrderScreen extends StatefulWidget {
  const PlaceOrderScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  static Future<void> open(
    BuildContext context,
    String symbol, {
    OrderSide side = OrderSide.buy,
  }) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PlaceOrderScreen(symbol: symbol, initialSide: side),
        ),
      );

  @override
  State<PlaceOrderScreen> createState() => _PlaceOrderScreenState();
}

class _PlaceOrderScreenState extends State<PlaceOrderScreen> {
  final TextEditingController _quantity = TextEditingController(text: '1');
  late OrderSide _side = widget.initialSide;

  bool _edited = false;
  bool _submitting = false;
  String? _submitError;

  late AppServices _services;
  Listenable? _inputs;
  ValueListenable<Quote>? _quoteListenable;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _services = AppScope.of(context);
    final instrument = Instruments.bySymbol(widget.symbol);
    if (instrument == null) return;
    _quoteListenable ??= _services.prices.watch(widget.symbol);
    _inputs ??= Listenable.merge([
      _quoteListenable!,
      _quantity,
      _services.portfolio,
      _services.settings,
    ]);
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  void _setQuantity(int value) {
    Haptics.light();
    final clamped = value.clamp(1, OrderRules.maxQuantity).toInt();
    _quantity.value = TextEditingValue(
      text: '$clamped',
      selection: TextSelection.collapsed(offset: '$clamped'.length),
    );
    setState(() {
      _edited = true;
      _submitError = null;
    });
  }

  void _step(int delta) {
    final current = OrderRules.parseQuantity(_quantity.text).quantity ?? 0;
    _setQuantity(current + delta);
  }

  void _submit() {
    if (_submitting) return;
    final parsed = OrderRules.parseQuantity(_quantity.text);
    final quantity = parsed.quantity;
    if (quantity == null) {
      setState(() {
        _edited = true;
        _submitError = parsed.error;
      });
      return;
    }

    setState(() => _submitting = true);
    final result = _services.portfolio.placeOrder(
      symbol: widget.symbol,
      side: _side,
      quantity: quantity,
      zeroBrokerage: _services.settings.isZeroBrokerageActive,
    );
    switch (result) {
      case OrderFilled(:final order):
        Haptics.medium();
        _services.alerts.recordActivity(
          source: NotificationSource.order,
          symbol: order.symbol,
          price: order.price,
          title:
              '${order.side.label} ${formatQuantity(order.quantity)} ${order.symbol}',
          body:
              'Filled @ ${formatInr(order.price)} · Total ${formatInr(order.value)}',
          fireOsNotification: _services.settings.alertsEnabled,
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => OrderConfirmationScreen(order: order),
          ),
        );
      case OrderRejected(:final reason):
        Haptics.heavy();
        setState(() {
          _submitting = false;
          _submitError = reason;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final theme = Theme.of(context);
    final instrument = Instruments.bySymbol(widget.symbol);
    final inputs = _inputs;

    if (instrument == null || inputs == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Place Order')),
        body: EmptyState(
          icon: LucideIcons.circleAlert,
          title: 'Unknown stock',
          message: '"${widget.symbol}" is not available for trading.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CompanyLogo(symbol: instrument.symbol, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_side.label} ${instrument.symbol}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    instrument.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ValueListenableBuilder<Quote>(
              valueListenable: _quoteListenable!,
              builder: (context, q, _) => PriceFlash(
                quote: _quoteListenable!,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: palette.border),
                  ),
                  child: Text(
                    formatInr(q.ltp),
                    style: AppText.numeric.copyWith(
                      color: palette.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: inputs,
          builder: (context, _) {
            final quote = _quoteListenable!.value;
            final portfolio = _services.portfolio;
            final holding = portfolio.holdingOf(widget.symbol);
            final balance = portfolio.balance;

            final parsed = OrderRules.parseQuantity(_quantity.text);
            final quantity = parsed.quantity;
            final ruleError = quantity == null
                ? null
                : OrderRules.check(
                    symbol: widget.symbol,
                    side: _side,
                    quantity: quantity,
                    price: quote.ltp,
                    availableBalance: balance,
                    heldQuantity: holding?.quantity ?? 0,
                  );
            final fieldError = parsed.error != null
                ? (_edited ? parsed.error : null)
                : ruleError;
            final canSubmit =
                !_submitting && quantity != null && ruleError == null;
            final orderValue = quantity == null ? null : quote.ltp * quantity;
            final charges = orderValue == null
                ? null
                : TradeCharges.compute(
                    side: _side,
                    tradeValue: orderValue,
                    zeroBrokerage: _services.settings.isZeroBrokerageActive,
                  );
            final sideColor =
                _side == OrderSide.buy ? AppColors.gain : AppColors.loss;

            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                    children: [
                      _OrderSideToggle(
                        selected: _side,
                        onChanged: (next) {
                          Haptics.selection();
                          setState(() {
                            _side = next;
                            _submitError = null;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _BadgePill(
                            label: 'NSE · Delivery',
                            color: palette.textSecondary,
                            bgColor: palette.surface,
                            borderColor: palette.border,
                          ),
                          _BadgePill(
                            label: 'Market Order',
                            color: palette.textSecondary,
                            bgColor: palette.surface,
                            borderColor: palette.border,
                          ),
                          if (_services.settings.isZeroBrokerageActive)
                            _BadgePill(
                              label: '0% Brokerage',
                              color: palette.accent,
                              bgColor:
                                  AppColors.accentGlow.withValues(alpha: 0.14),
                              borderColor:
                                  palette.accent.withValues(alpha: 0.35),
                            ),
                        ],
                      ),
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
                            Row(
                              children: [
                                Text(
                                  'Quantity (shares)',
                                  style: TextStyle(
                                    color: palette.textSecondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                if (_side == OrderSide.sell &&
                                    holding != null &&
                                    holding.quantity > 0)
                                  GestureDetector(
                                    onTap: () =>
                                        _setQuantity(holding.quantity),
                                    child: Text(
                                      'Max: ${formatQuantity(holding.quantity)}',
                                      style: AppText.numeric.copyWith(
                                        color: palette.accent,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: palette.surfaceElevated,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: fieldError != null
                                      ? AppColors.loss.withValues(alpha: 0.7)
                                      : palette.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    tooltip: 'Decrease',
                                    icon: Icon(
                                      LucideIcons.minus,
                                      size: 18,
                                      color: palette.textPrimary,
                                    ),
                                    onPressed: () => _step(-1),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: _quantity,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        signed: true,
                                        decimal: true,
                                      ),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[0-9.\-]'),
                                        ),
                                        LengthLimitingTextInputFormatter(10),
                                      ],
                                      textInputAction: TextInputAction.done,
                                      onChanged: (_) {
                                        if (!_edited || _submitError != null) {
                                          setState(() {
                                            _edited = true;
                                            _submitError = null;
                                          });
                                        }
                                      },
                                      onSubmitted: (_) => _submit(),
                                      style: AppText.numeric.copyWith(
                                        color: palette.textPrimary,
                                        fontSize: 22,
                                        fontWeight: FontWeight.w700,
                                      ),
                                      textAlign: TextAlign.center,
                                      decoration: const InputDecoration(
                                        border: InputBorder.none,
                                        enabledBorder: InputBorder.none,
                                        focusedBorder: InputBorder.none,
                                        filled: false,
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(
                                          vertical: 10,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Increase',
                                    icon: Icon(
                                      LucideIcons.plus,
                                      size: 18,
                                      color: palette.textPrimary,
                                    ),
                                    onPressed: () => _step(1),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                for (final preset in const [1, 5, 10, 25])
                                  InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: () => _setQuantity(preset),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: quantity == preset
                                            ? AppColors.accentGlow
                                                .withValues(alpha: 0.16)
                                            : palette.surfaceElevated,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: quantity == preset
                                              ? palette.accent
                                                  .withValues(alpha: 0.45)
                                              : palette.border,
                                        ),
                                      ),
                                      child: Text(
                                        '$preset',
                                        style: AppText.numeric.copyWith(
                                          color: quantity == preset
                                              ? palette.accent
                                              : palette.textPrimary,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              fieldError ??
                                  'Whole shares, 1 – ${formatQuantity(OrderRules.maxQuantity)}',
                              style: TextStyle(
                                color: fieldError != null
                                    ? palette.lossText
                                    : palette.textSecondary,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: palette.border),
                        ),
                        child: Column(
                          children: [
                            DetailRow(
                              label: 'Market price (LTP)',
                              value: formatInr(quote.ltp),
                            ),
                            DetailRow(
                              label: 'Est. order value',
                              value: orderValue == null
                                  ? '—'
                                  : formatInr(orderValue),
                              emphasize: true,
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: Divider(),
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: DetailRow(
                                    label: 'Available balance',
                                    value: formatInr(balance),
                                  ),
                                ),
                                if (_side == OrderSide.buy) ...[
                                  const SizedBox(width: 8),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => WalletTopUpSheet.show(context),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.accentGlow
                                            .withValues(alpha: 0.16),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '+ Top up',
                                        style: TextStyle(
                                          color: palette.accent,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (_side == OrderSide.buy)
                              DetailRow(
                                label: 'Balance after order',
                                value: orderValue == null
                                    ? '—'
                                    : formatInr(balance - orderValue),
                                valueColor:
                                    orderValue != null && orderValue > balance
                                        ? palette.lossText
                                        : null,
                              )
                            else ...[
                              DetailRow(
                                label: 'Shares held',
                                value: formatQuantity(holding?.quantity ?? 0),
                              ),
                              if (holding != null)
                                DetailRow(
                                  label: 'Avg cost',
                                  value: formatInr(holding.averagePrice),
                                ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (charges != null) ...[
                        ChargesBreakdownCard(
                          charges: charges,
                          initiallyExpanded: true,
                          promoDaysLeft:
                              _services.settings.zeroBrokerageDaysLeft,
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: palette.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: palette.border),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              LucideIcons.info,
                              size: 17,
                              color: Color(0xFF3B82F6),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Market order will be executed at the best '
                                'available NSE price, which may differ slightly '
                                'from the displayed LTP.',
                                style: TextStyle(
                                  color: palette.textSecondary,
                                  fontSize: 12,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (_submitError != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.loss.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      _submitError!,
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: palette.lossText),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: sideColor,
                      disabledBackgroundColor:
                          sideColor.withValues(alpha: 0.25),
                      foregroundColor: Colors.white,
                      disabledForegroundColor: Colors.white54,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: canSubmit ? _submit : null,
                    child: Text(
                      quantity == null
                          ? _side.label.toUpperCase()
                          : '${_side.label.toUpperCase()} ${formatQuantity(quantity)} × ${widget.symbol}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OrderSideToggle extends StatelessWidget {
  const _OrderSideToggle({required this.selected, required this.onChanged});

  final OrderSide selected;
  final ValueChanged<OrderSide> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      height: 46,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          _segment(
            palette: palette,
            label: 'Buy',
            active: selected == OrderSide.buy,
            activeColor: AppColors.gain,
            onTap: () => onChanged(OrderSide.buy),
          ),
          _segment(
            palette: palette,
            label: 'Sell',
            active: selected == OrderSide.sell,
            activeColor: AppColors.loss,
            onTap: () => onChanged(OrderSide.sell),
          ),
        ],
      ),
    );
  }

  Widget _segment({
    required AppPalette palette,
    required String label,
    required bool active,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? activeColor : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: active ? Colors.white : palette.textSecondary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.label,
    required this.color,
    required this.bgColor,
    required this.borderColor,
  });

  final String label;
  final Color color;
  final Color bgColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
