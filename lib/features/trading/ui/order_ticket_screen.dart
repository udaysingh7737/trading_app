import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/price_flash.dart';
import '../../../market/instrument.dart';
import '../../../market/quote.dart';
import '../order.dart';
import '../order_rules.dart';
import '../portfolio_controller.dart';
import 'order_confirmation_screen.dart';

/// Buy/Sell ticket for a single stock (simulated market order).
///
/// Everything on the form — LTP, projected value, balance after, and the
/// inline validation — is recomputed whenever the quote, the quantity text
/// or the portfolio changes. On submit the order executes at the LTP *at that
/// instant* (read by the PortfolioController, not taken from the UI).
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({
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
          builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side),
        ),
      );

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  final TextEditingController _quantity = TextEditingController(text: '1');
  late OrderSide _side = widget.initialSide;

  /// Don't nag with "Enter a quantity" before the user has typed anything.
  bool _edited = false;
  bool _submitting = false;
  String? _submitError;

  late AppServices _services;
  Listenable? _inputs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _services = AppScope.of(context);
    if (_inputs == null && _services.prices.isKnown(widget.symbol)) {
      _inputs = Listenable.merge([
        _services.prices.watch(widget.symbol),
        _quantity,
        _services.portfolio,
      ]);
    }
  }

  @override
  void dispose() {
    _quantity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final instrument = Instruments.bySymbol(widget.symbol);
    final inputs = _inputs;
    if (instrument == null || inputs == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Order')),
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'Unknown stock',
          message: '"${widget.symbol}" is not available for trading.',
        ),
      );
    }

    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(instrument.symbol),
            Text(
              instrument.name,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: inputs,
          builder: (context, _) => _buildForm(context),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final quoteListenable = _services.prices.watch(widget.symbol);
    final quote = quoteListenable.value;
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
    final canSubmit = !_submitting && quantity != null && ruleError == null;
    final orderValue = quantity == null ? null : quote.ltp * quantity;
    final sideColor = _side == OrderSide.buy ? AppColors.gain : AppColors.loss;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _QuoteHeader(listenable: quoteListenable, quote: quote),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<OrderSide>(
                  segments: const [
                    ButtonSegment(value: OrderSide.buy, label: Text('BUY')),
                    ButtonSegment(value: OrderSide.sell, label: Text('SELL')),
                  ],
                  selected: {_side},
                  showSelectedIcon: false,
                  onSelectionChanged: (selection) => setState(() {
                    _side = selection.first;
                    _submitError = null;
                  }),
                  style: ButtonStyle(
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? sideColor.withValues(alpha: 0.25)
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _quantity,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                  decimal: true,
                ),
                // Allow '-' and '.' to be typed so we can explain *why* they're
                // invalid, rather than silently swallowing keystrokes.
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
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
                style: AppText.numeric.merge(theme.textTheme.titleMedium),
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'Quantity (shares)',
                  errorText: fieldError,
                  errorMaxLines: 3,
                  helperText: fieldError == null
                      ? 'Whole shares, 1 – ${formatQuantity(OrderRules.maxQuantity)}'
                      : null,
                  prefixIcon: IconButton(
                    tooltip: 'Decrease',
                    icon: const Icon(Icons.remove),
                    onPressed: () => _step(-1),
                  ),
                  suffixIcon: IconButton(
                    tooltip: 'Increase',
                    icon: const Icon(Icons.add),
                    onPressed: () => _step(1),
                  ),
                ),
              ),
              const SizedBox(height: 16),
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
                      DetailRow(
                        label: 'Market price (LTP)',
                        value: formatInr(quote.ltp),
                      ),
                      DetailRow(
                        label: 'Est. order value',
                        value: orderValue == null ? '—' : formatInr(orderValue),
                        emphasize: true,
                      ),
                      const Divider(),
                      DetailRow(
                        label: 'Available balance',
                        value: formatInr(balance),
                      ),
                      if (_side == OrderSide.buy)
                        DetailRow(
                          label: 'Balance after order',
                          value: orderValue == null
                              ? '—'
                              : formatInr(balance - orderValue),
                          valueColor: orderValue != null && orderValue > balance
                              ? AppColors.loss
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
              ),
              const SizedBox(height: 12),
              Text(
                'Market order · fills at the LTP at the moment you submit, '
                'which may differ slightly from the price shown.',
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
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
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _submitError!,
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.loss),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: sideColor,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(52),
            ),
            onPressed: canSubmit ? _submit : null,
            child: Text(
              quantity == null
                  ? _side.label.toUpperCase()
                  : '${_side.label.toUpperCase()} ${formatQuantity(quantity)} × ${widget.symbol}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  void _step(int delta) {
    final current = OrderRules.parseQuantity(_quantity.text).quantity ?? 0;
    final next = (current + delta).clamp(1, OrderRules.maxQuantity).toInt();
    _quantity.value = TextEditingValue(
      text: '$next',
      selection: TextSelection.collapsed(offset: '$next'.length),
    );
    setState(() {
      _edited = true;
      _submitError = null;
    });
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
    );
    switch (result) {
      case OrderFilled(:final order):
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => OrderConfirmationScreen(order: order),
          ),
        );
      case OrderRejected(:final reason):
        // E.g. the price ticked up between render and submit and the order
        // no longer fits the balance.
        setState(() {
          _submitting = false;
          _submitError = reason;
        });
    }
  }
}

class _QuoteHeader extends StatelessWidget {
  const _QuoteHeader({required this.listenable, required this.quote});

  final ValueListenable<Quote> listenable;
  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('LTP', style: muted),
              PriceFlash(
                quote: listenable,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    formatInr(quote.ltp),
                    style: AppText.numeric
                        .merge(theme.textTheme.headlineMedium)
                        .copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              ChangeText(
                change: quote.change,
                percent: quote.changePercent,
                textAlign: TextAlign.start,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('High ${formatInr(quote.high)}',
                style: AppText.numeric.merge(muted)),
            Text('Low ${formatInr(quote.low)}',
                style: AppText.numeric.merge(muted)),
            Text('Prev ${formatInr(quote.previousClose)}',
                style: AppText.numeric.merge(muted)),
          ],
        ),
      ],
    );
  }
}
