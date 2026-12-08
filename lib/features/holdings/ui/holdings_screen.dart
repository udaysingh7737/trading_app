import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../trading/ui/order_history_screen.dart';
import '../holdings_view_model.dart';
import 'holding_row.dart';

/// Portfolio with live P&L.
///
/// Rebuild budget per tick:
/// * each [HoldingRow] rebuilds only for its own symbol;
/// * the summary rebuilds for any held symbol (it must, to stay equal to the
///   sum of the rows — both read the same quotes in the same frame);
/// * the list itself rebuilds only when the sorted order changes.
class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({super.key});

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  HoldingsViewModel? _viewModel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_viewModel == null) {
      final services = AppScope.of(context);
      _viewModel = HoldingsViewModel(
        portfolio: services.portfolio,
        prices: services.prices,
      );
    }
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = _viewModel!;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          IconButton(
            tooltip: 'Order history',
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => OrderHistoryScreen.open(context),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: vm,
        builder: (context, _) {
          final holdings = vm.portfolio.holdings;
          final order = vm.order;
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(child: HoldingsSummary(viewModel: vm)),
              if (holdings.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: EmptyState(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'No holdings yet',
                    message: 'Stocks you buy will show up here with live P&L.',
                    action: FilledButton.icon(
                      onPressed: () => AppScope.of(context).currentTab.value =
                          HomeTab.markets,
                      icon: const Icon(Icons.show_chart),
                      label: const Text('Explore markets'),
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(child: _SortBar(viewModel: vm)),
                const SliverToBoxAdapter(child: Divider()),
                SliverList.separated(
                  itemCount: order.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, i) {
                    final holding = holdings[order[i]]!;
                    // Keyed by symbol so a re-sort moves rows (and their
                    // flash state) instead of rebinding them.
                    return HoldingRow(
                      key: ValueKey(holding.symbol),
                      holding: holding,
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.viewModel});

  final HoldingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final count = viewModel.portfolio.holdings.length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$count ${count == 1 ? 'holding' : 'holdings'}',
              style: theme.textTheme.labelLarge,
            ),
          ),
          for (final field in HoldingsSortField.values)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                visualDensity: VisualDensity.compact,
                showCheckmark: false,
                selected: viewModel.field == field,
                onSelected: (_) => viewModel.sortBy(field),
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(field.label),
                    if (viewModel.field == field)
                      Icon(
                        viewModel.descending
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                        size: 14,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Totals across all holdings. Listens to every held symbol so it updates in
/// the same frame as the rows and always equals their sum.
class HoldingsSummary extends StatelessWidget {
  const HoldingsSummary({super.key, required this.viewModel});

  final HoldingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListenableBuilder(
        listenable: viewModel.priceChanges,
        builder: (context, _) {
          final totals = viewModel.totals();
          final pnlColor = AppColors.forSign(totals.pnl.paise.sign);
          return Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: LabeledValue(
                      label: 'Current value',
                      value: formatInr(totals.currentValue),
                      large: true,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        LabeledValue(
                          label: 'Total P&L',
                          value: formatInr(totals.pnl, signed: true),
                          valueColor: pnlColor,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          large: true,
                        ),
                        Text(
                          formatPercent(totals.pnlPercent),
                          style: AppText.numeric
                              .merge(theme.textTheme.labelMedium)
                              .copyWith(color: pnlColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: LabeledValue(
                      label: 'Invested',
                      value: formatInr(totals.invested),
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: 'Available cash',
                      value: formatInr(viewModel.portfolio.balance),
                      crossAxisAlignment: CrossAxisAlignment.end,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
