import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_bar_actions.dart';
import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/haptics.dart';
import '../mutual_fund.dart';
import '../mutual_fund_controller.dart';
import 'mutual_fund_detail_screen.dart';

enum _MfSection { dashboard, explore, sips }

/// Mutual Funds hub combining a Groww/INDmoney-style Portfolio Dashboard
/// (holdings, XIRR, 1D return, allocation), Fund Explorer, and SIP Manager.
class MutualFundsScreen extends StatefulWidget {
  const MutualFundsScreen({super.key});

  @override
  State<MutualFundsScreen> createState() => _MutualFundsScreenState();
}

class _MutualFundsScreenState extends State<MutualFundsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _MfSection _section = _MfSection.dashboard;
  MutualFundCategory _category = MutualFundCategory.all;
  bool _searching = false;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final mf = services.mutualFunds;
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
                          'Mutual Funds',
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
                          'Direct · Zero Commission',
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
                    tooltip: _searching ? 'Close search' : 'Search funds',
                    active: _searching,
                    onPressed: () {
                      Haptics.selection();
                      setState(() {
                        _searching = !_searching;
                        if (_searching) {
                          _section = _MfSection.explore;
                        } else {
                          _searchCtrl.clear();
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
                  controller: _searchCtrl,
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Search mutual fund or AMC...',
                    prefixIcon: const Icon(LucideIcons.search, size: 18),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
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
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: _SectionTabs(
                selected: _section,
                mf: mf,
                onChanged: (next) {
                  Haptics.selection();
                  setState(() => _section = next);
                },
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: mf,
                builder: (context, _) => switch (_section) {
                  _MfSection.dashboard => _DashboardView(
                      mf: mf,
                      onExplore: () =>
                          setState(() => _section = _MfSection.explore),
                    ),
                  _MfSection.explore => _ExploreView(
                      category: _category,
                      query: _query,
                      onCategoryChanged: (c) {
                        Haptics.selection();
                        setState(() => _category = c);
                      },
                    ),
                  _MfSection.sips => _SipsView(
                      mf: mf,
                      onExplore: () =>
                          setState(() => _section = _MfSection.explore),
                    ),
                },
              ),
            ),
          ],
        ),
    );
  }
}

class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    required this.selected,
    required this.mf,
    required this.onChanged,
  });

  final _MfSection selected;
  final MutualFundController mf;
  final ValueChanged<_MfSection> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ListenableBuilder(
      listenable: mf,
      builder: (context, _) {
        final items = [
          (_MfSection.dashboard, 'Dashboard (${mf.holdings.length})'),
          (_MfSection.explore, 'Explore'),
          (_MfSection.sips, 'SIPs (${mf.activeSipCount})'),
        ];
        return Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              for (final (sec, label) in items)
                Expanded(
                  child: GestureDetector(
                    onTap: () => onChanged(sec),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected == sec
                            ? AppColors.accentGlow.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                        border: selected == sec
                            ? Border.all(
                                color: palette.accent.withValues(alpha: 0.35),
                              )
                            : null,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          style: TextStyle(
                            color: selected == sec
                                ? palette.accent
                                : palette.textSecondary,
                            fontSize: 12.5,
                            fontWeight: selected == sec
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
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

class _DashboardView extends StatelessWidget {
  const _DashboardView({required this.mf, required this.onExplore});

  final MutualFundController mf;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final holdings = mf.holdings;
    final totalReturns = mf.totalReturns;
    final returnsPos = !totalReturns.isNegative;
    final dayReturns = mf.oneDayReturns;
    final dayPos = !dayReturns.isNegative;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        // Groww / INDmoney-style Mutual Fund Dashboard Hero Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: palette.isLight
                ? null
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF131D24), Color(0xFF0E1718)],
                  ),
            color: palette.isLight ? palette.surface : null,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: palette.isLight
                  ? palette.border
                  : AppColors.accent.withValues(alpha: 0.18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mutual Fund Value',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accentGlow.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'XIRR ${formatPercent(mf.portfolioXirr)}',
                      style: AppText.numeric.copyWith(
                        color: palette.accent,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatInr(mf.totalCurrentValue),
                  style: AppText.numeric.copyWith(
                    color: palette.textPrimary,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${returnsPos ? '▲ ' : '▼ '}${formatInr(totalReturns, signed: true)} '
                '(${formatPercent(mf.totalReturnsPercent)}) Total Returns',
                style: AppText.numeric.copyWith(
                  color: returnsPos ? palette.gainText : palette.lossText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: LabeledValue(
                      label: 'Invested',
                      value: formatInr(mf.totalInvested),
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: '1D Return',
                      value: formatInr(dayReturns, signed: true),
                      valueColor: dayPos ? palette.gainText : palette.lossText,
                      crossAxisAlignment: CrossAxisAlignment.center,
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: 'Monthly SIP',
                      value: formatInr(mf.monthlySipTotal),
                      crossAxisAlignment: CrossAxisAlignment.end,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (holdings.isEmpty)
          EmptyState(
            icon: LucideIcons.pieChart,
            title: 'No mutual fund holdings yet',
            message:
                'Start a SIP from ₹100 or invest one-time in top direct funds.',
            action: FilledButton.icon(
              onPressed: onExplore,
              icon: const Icon(LucideIcons.sparkles, size: 18),
              label: const Text('Explore mutual funds'),
            ),
          )
        else ...[
          _AllocationCard(holdings: holdings),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your Fund Holdings (${holdings.length})',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onExplore,
                child: const Text('+ Add fund'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          for (final h in holdings) ...[
            _HoldingFundCard(holding: h),
            const SizedBox(height: 10),
          ],
        ],
      ],
    );
  }
}

class _AllocationCard extends StatelessWidget {
  const _AllocationCard({required this.holdings});

  final List<MutualFundHolding> holdings;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final byCat = <MutualFundCategory, int>{};
    var total = 0;
    for (final h in holdings) {
      final f = MutualFundsCatalog.byId(h.fundId);
      if (f == null) continue;
      final v = h.currentValue(f.nav).paise;
      byCat[f.category] = (byCat[f.category] ?? 0) + v;
      total += v;
    }
    if (total == 0) return const SizedBox.shrink();

    final colors = {
      MutualFundCategory.equity: AppColors.accentGlow,
      MutualFundCategory.indexFund: const Color(0xFF38BDF8),
      MutualFundCategory.midSmall: const Color(0xFFA855F7),
      MutualFundCategory.taxSaver: const Color(0xFFF59E0B),
      MutualFundCategory.hybrid: const Color(0xFFEC4899),
    };

    return Container(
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
            'Category Allocation',
            style: TextStyle(
              color: palette.textPrimary,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: Row(
                children: [
                  for (final entry in byCat.entries)
                    Expanded(
                      flex: (entry.value * 1000 ~/ total).clamp(1, 1000),
                      child: Container(
                        color: colors[entry.key] ?? palette.accent,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final entry in byCat.entries)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors[entry.key] ?? palette.accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${entry.key.label} ${(entry.value * 100 / total).toStringAsFixed(0)}%',
                      style: AppText.numeric.copyWith(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HoldingFundCard extends StatelessWidget {
  const _HoldingFundCard({required this.holding});

  final MutualFundHolding holding;

  @override
  Widget build(BuildContext context) {
    final fund = MutualFundsCatalog.byId(holding.fundId);
    if (fund == null) return const SizedBox.shrink();
    final palette = AppPalette.of(context);
    final cur = holding.currentValue(fund.nav);
    final pnl = holding.pnl(fund.nav);
    final pnlPct = holding.pnlPercent(fund.nav);
    final isPos = !pnl.isNegative;

    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Haptics.light();
          MutualFundDetailScreen.open(context, fund);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _AmcBadge(code: fund.amcShort),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fund.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${holding.units.toStringAsFixed(3)} units · Folio ${holding.folioNumber}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.numeric.copyWith(
                            color: palette.textSecondary,
                            fontSize: 11,
                          ),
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
                      label: 'Current',
                      value: formatInr(cur),
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: 'Invested',
                      value: formatInr(holding.invested),
                      crossAxisAlignment: CrossAxisAlignment.center,
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: 'Returns',
                      value:
                          '${formatInr(pnl, signed: true)} (${formatPercent(pnlPct)})',
                      valueColor: isPos ? palette.gainText : palette.lossText,
                      crossAxisAlignment: CrossAxisAlignment.end,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExploreView extends StatelessWidget {
  const _ExploreView({
    required this.category,
    required this.query,
    required this.onCategoryChanged,
  });

  final MutualFundCategory category;
  final String query;
  final ValueChanged<MutualFundCategory> onCategoryChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final q = query.trim().toLowerCase();
    final funds = MutualFundsCatalog.all.where((f) {
      if (category != MutualFundCategory.all && f.category != category) {
        return false;
      }
      if (q.isNotEmpty &&
          !f.name.toLowerCase().contains(q) &&
          !f.amc.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: MutualFundCategory.values.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final c = MutualFundCategory.values[i];
              final sel = c == category;
              return ChoiceChip(
                showCheckmark: false,
                label: Text(c.label),
                selected: sel,
                selectedColor: AppColors.accentGlow.withValues(alpha: 0.18),
                backgroundColor: palette.surface,
                side: BorderSide(
                  color: sel
                      ? palette.accent.withValues(alpha: 0.45)
                      : palette.border,
                ),
                labelStyle: TextStyle(
                  color: sel ? palette.accent : palette.textPrimary,
                  fontSize: 12.5,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                ),
                onSelected: (_) => onCategoryChanged(c),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: funds.isEmpty
              ? const EmptyState(
                  icon: LucideIcons.search,
                  title: 'No matching funds',
                  message: 'Try another fund name or category.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: funds.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) => _FundDiscoveryCard(fund: funds[i]),
                ),
        ),
      ],
    );
  }
}

class _FundDiscoveryCard extends StatelessWidget {
  const _FundDiscoveryCard({required this.fund});

  final MutualFund fund;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Haptics.light();
          MutualFundDetailScreen.open(context, fund);
        },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _AmcBadge(code: fund.amcShort),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fund.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${fund.category.label} · ${fund.riskLevel} Risk · ${fund.rating}★',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 11,
                          ),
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
                      label: 'NAV',
                      value: formatInr(fund.nav),
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: '1Y CAGR',
                      value: formatPercent(fund.cagr1y),
                      valueColor: palette.gainText,
                      crossAxisAlignment: CrossAxisAlignment.center,
                    ),
                  ),
                  Expanded(
                    child: LabeledValue(
                      label: '3Y CAGR',
                      value: formatPercent(fund.cagr3y),
                      valueColor: palette.gainText,
                      crossAxisAlignment: CrossAxisAlignment.end,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SipsView extends StatelessWidget {
  const _SipsView({required this.mf, required this.onExplore});

  final MutualFundController mf;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final sips = mf.sips;

    if (sips.isEmpty) {
      return EmptyState(
        icon: LucideIcons.calendar,
        title: 'No SIPs active',
        message: 'Automate your wealth creation with a monthly SIP from ₹100.',
        action: FilledButton.icon(
          onPressed: onExplore,
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text('Start a SIP'),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            children: [
              Icon(LucideIcons.calendar, color: palette.accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Monthly SIP',
                      style: TextStyle(
                        color: palette.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      formatInr(mf.monthlySipTotal),
                      style: AppText.numeric.copyWith(
                        color: palette.textPrimary,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onExplore,
                child: const Text('+ New SIP'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final sip in sips) ...[
          _SipCard(sip: sip, mf: mf),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _SipCard extends StatelessWidget {
  const _SipCard({required this.sip, required this.mf});

  final MutualFundSip sip;
  final MutualFundController mf;

  @override
  Widget build(BuildContext context) {
    final fund = MutualFundsCatalog.byId(sip.fundId);
    if (fund == null) return const SizedBox.shrink();
    final palette = AppPalette.of(context);

    return Container(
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
              _AmcBadge(code: fund.amcShort),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      fund.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatInr(sip.amount)}/month · '
                      'Every ${sip.dayOfMonth}th · ${sip.installmentsPaid} paid',
                      style: AppText.numeric.copyWith(
                        color: palette.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (sip.active ? AppColors.gain : Colors.amber)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  sip.active ? 'ACTIVE' : 'PAUSED',
                  style: TextStyle(
                    color: sip.active ? palette.gainText : Colors.amber,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {
                  Haptics.selection();
                  mf.toggleSipActive(sip.id);
                },
                icon: Icon(
                  sip.active ? LucideIcons.pause : LucideIcons.play,
                  size: 14,
                ),
                label: Text(sip.active ? 'Pause' : 'Resume'),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: () {
                  Haptics.medium();
                  mf.cancelSip(sip.id);
                },
                icon: Icon(
                  LucideIcons.xCircle,
                  size: 15,
                  color: palette.lossText,
                ),
                label: Text(
                  'Cancel',
                  style: TextStyle(color: palette.lossText),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AmcBadge extends StatelessWidget {
  const _AmcBadge({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.accentGlow.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: palette.accent.withValues(alpha: 0.35)),
      ),
      child: Text(
        code,
        style: TextStyle(
          color: palette.accent,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
