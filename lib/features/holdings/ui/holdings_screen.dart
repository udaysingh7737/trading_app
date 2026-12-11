import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_bar_actions.dart';
import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/haptics.dart';
import '../../../core/widgets/sparkline.dart';
import '../../../market/instrument.dart';
import '../../trading/ui/order_history_screen.dart';
import '../../trading/ui/wallet_top_up_sheet.dart';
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
  final TextEditingController _searchController = TextEditingController();
  bool _searching = false;
  String _query = '';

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
    _searchController.dispose();
    _viewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = _viewModel!;
    final palette = AppPalette.of(context);
    return Scaffold(
      body: Column(
        children: [
          BlendedHeader(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const UserAvatarMenu(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Portfolio',
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.35,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Track your investments',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textSecondary.withValues(alpha: 0.85),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w400,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  CircleActionButton(
                    icon: _searching ? LucideIcons.x : LucideIcons.search,
                    tooltip: _searching ? 'Close search' : 'Search holdings',
                    active: _searching,
                    onPressed: () {
                      Haptics.selection();
                      setState(() {
                        _searching = !_searching;
                        if (!_searching) {
                          _searchController.clear();
                          _query = '';
                        }
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  const NotificationBellButton(),
                ],
              ),
            ),
          ),
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Filter holdings by symbol or company...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ListenableBuilder(
                listenable: vm,
                builder: (context, _) {
                  final holdings = vm.portfolio.holdings;
                  final q = _query.trim().toLowerCase();
                  final order = q.isEmpty
                      ? vm.order
                      : vm.order.where((sym) {
                          final name =
                              Instruments.bySymbol(sym)?.name.toLowerCase() ??
                                  '';
                          return sym.toLowerCase().contains(q) ||
                              name.contains(q);
                        }).toList();

                  return CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(child: HoldingsSummary(viewModel: vm)),
                      SliverToBoxAdapter(child: _WalletCard(viewModel: vm)),
                      if (holdings.isEmpty)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: EmptyState(
                            icon: LucideIcons.wallet,
                            title: 'No holdings yet',
                            message:
                                'Stocks you buy will show up here with live P&L.',
                            action: FilledButton.icon(
                              onPressed: () {
                                Haptics.selection();
                                AppScope.of(context).currentTab.value =
                                    HomeTab.markets;
                              },
                              icon: const Icon(LucideIcons.trendingUp, size: 18),
                              label: const Text('Explore markets'),
                            ),
                          ),
                        )
                      else ...[
                        SliverToBoxAdapter(child: _SortBar(viewModel: vm)),
                        if (order.isEmpty)
                          const SliverFillRemaining(
                            hasScrollBody: false,
                            child: EmptyState(
                              icon: LucideIcons.search,
                              title: 'No matching holdings',
                              message: 'Try another symbol or clear the filter.',
                            ),
                          )
                        else
                          SliverList.builder(
                            itemCount: order.length,
                            itemBuilder: (context, i) {
                              final holding = holdings[order[i]]!;
                              // Keyed by symbol so a re-sort moves rows (and
                              // their flash state) instead of rebinding them.
                              return HoldingRow(
                                key: ValueKey(holding.symbol),
                                holding: holding,
                              );
                            },
                          ),
                        const SliverToBoxAdapter(child: _GrowPortfolioCard()),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
    );
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({required this.viewModel});

  final HoldingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final count = viewModel.portfolio.holdings.length;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 2, 16, 14),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.accentGlow.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: palette.accent.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              'My Holdings ($count)',
              style: TextStyle(
                color: palette.accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 4),
          for (final field in HoldingsSortField.values)
            Expanded(
              child: _SortPill(
                label: field.label,
                selected: viewModel.field == field,
                descending: viewModel.descending,
                onTap: () {
                  Haptics.selection();
                  viewModel.sortBy(field);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _SortPill extends StatelessWidget {
  const _SortPill({
    required this.label,
    required this.selected,
    required this.descending,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool descending;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final fg = selected ? palette.accent : palette.textSecondary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: selected
            ? BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
              )
            : null,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 2),
                Icon(
                  descending ? LucideIcons.arrowDown : LucideIcons.arrowUp,
                  size: 13,
                  color: fg,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Totals across all holdings with live portfolio sparkline. Listens to every
/// held symbol so it updates in the same frame as the rows and always equals
/// their sum.
class HoldingsSummary extends StatefulWidget {
  const HoldingsSummary({super.key, required this.viewModel});

  final HoldingsViewModel viewModel;

  @override
  State<HoldingsSummary> createState() => _HoldingsSummaryState();
}

class _HoldingsSummaryState extends State<HoldingsSummary> {
  final SparklineHistory _history = SparklineHistory(
    seedKey: 'PORTFOLIO_HERO',
    initialValue: 100000,
    capacity: 26,
  );
  bool _seeded = false;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: palette.isLight
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF131D24),
                  Color(0xFF0E1718),
                ],
              ),
        color: palette.isLight ? palette.surface : null,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: palette.isLight
              ? palette.border
              : AppColors.accent.withValues(alpha: 0.16),
        ),
      ),
      child: ListenableBuilder(
        listenable: Listenable.merge([
          widget.viewModel.priceChanges,
          widget.viewModel.portfolio,
        ]),
        builder: (context, _) {
          final totals = widget.viewModel.totals();
          final balance = widget.viewModel.portfolio.balance;
          final sign = totals.pnl.paise.sign;
          final pnlColor = sign == 0
              ? palette.textSecondary
              : (sign < 0 ? palette.lossText : palette.gainText);
          final sparkColor = sign < 0 ? AppColors.loss : AppColors.gain;
          final arrow = sign > 0 ? '▲ ' : (sign < 0 ? '▼ ' : '');

          final curveVal = totals.currentValue.isPositive
              ? totals.currentValue.paise
              : balance.paise;
          if (!_seeded && curveVal > 0) {
            _seeded = true;
            final seeded = SparklineHistory(
              seedKey: 'PORTFOLIO_CURVE',
              initialValue: curveVal,
              capacity: 26,
            );
            _history.replaceAll(seeded.points);
          } else if (curveVal > 0) {
            _history.push(curveVal);
          }

          return Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 60,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Value',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatInr(totals.currentValue),
                            style: AppText.numeric.copyWith(
                              color: palette.textPrimary,
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$arrow${formatPercent(totals.pnlPercent)} '
                            '(${formatInr(totals.pnl, signed: true)})',
                            style: AppText.numeric.copyWith(
                              color: pnlColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 118,
                    height: 64,
                    child: SparklineChart(
                      points: _history.points,
                      color: sparkColor,
                      strokeWidth: 1.8,
                      showEndpointGlow: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: LabeledValue(
                        label: 'Invested',
                        value: formatInr(totals.invested),
                      ),
                    ),
                    Container(width: 1, color: palette.border),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 12),
                        child: LabeledValue(
                          label: 'Total P&L',
                          value: formatInr(totals.pnl, signed: true),
                          valueColor: pnlColor,
                          crossAxisAlignment: CrossAxisAlignment.end,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GrowPortfolioCard extends StatelessWidget {
  const _GrowPortfolioCard();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: palette.isLight
            ? null
            : const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFF10221D),
                  Color(0xFF0C1816),
                ],
              ),
        color: palette.isLight ? palette.surface : null,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.accentGlow.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.lightbulb,
              color: palette.accent,
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Grow your portfolio',
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Explore top performing stocks',
                  style: TextStyle(
                    color: palette.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              Haptics.selection();
              AppScope.of(context).currentTab.value = HomeTab.markets;
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.accentGlow.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: palette.accent.withValues(alpha: 0.45),
                ),
              ),
              child: Text(
                'Explore →',
                style: TextStyle(
                  color: palette.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({required this.viewModel});

  final HoldingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ListenableBuilder(
      listenable: viewModel.portfolio,
      builder: (context, _) {
        final balance = viewModel.portfolio.balance;
        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.accentGlow.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  LucideIcons.wallet,
                  color: palette.accent,
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Wallet Balance',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11.5,
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () {
                            Haptics.light();
                            WalletTopUpSheet.show(context);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentGlow.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '+ Top up',
                              style: TextStyle(
                                color: palette.accent,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatInr(balance),
                        style: AppText.numeric.copyWith(
                          color: palette.textPrimary,
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Order history',
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Haptics.light();
                    OrderHistoryScreen.open(context);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      'View Wallet →',
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
