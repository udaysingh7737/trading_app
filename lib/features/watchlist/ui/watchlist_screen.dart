import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_bar_actions.dart';
import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/haptics.dart';
import '../../../market/index_spec.dart';
import '../../../market/instrument.dart';
import '../../../market/market_history_service.dart';
import '../../../market/price_store.dart';
import '../../../market/ui/index_detail_screen.dart';
import '../watchlist.dart';
import '../watchlist_controller.dart';
import 'stock_picker_sheet.dart';
import 'watchlist_name_dialog.dart';
import 'watchlist_row.dart';

enum _WatchlistAction { rename, delete }

enum _WatchlistSort {
  standard('Default'),
  symbol('A-Z'),
  changePercent('Change %'),
  ltp('LTP');

  const _WatchlistSort(this.label);
  final String label;
}

/// Kite-inspired Watchlists screen: top indices strip, inline instrument
/// search, underline watchlist tabs, sort bar, and live rows.
class WatchlistScreen extends StatefulWidget {
  const WatchlistScreen({super.key});

  @override
  State<WatchlistScreen> createState() => _WatchlistScreenState();
}

class _WatchlistScreenState extends State<WatchlistScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  _WatchlistSort _sort = _WatchlistSort.standard;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> _visibleSymbols(Watchlist w, PriceStore prices) {
    final q = _query.trim().toLowerCase();
    final items = q.isEmpty
        ? List<String>.from(w.symbols)
        : w.symbols.where((sym) {
            final name = Instruments.bySymbol(sym)?.name.toLowerCase() ?? '';
            return sym.toLowerCase().contains(q) || name.contains(q);
          }).toList();

    switch (_sort) {
      case _WatchlistSort.standard:
        break;
      case _WatchlistSort.symbol:
        items.sort((a, b) => a.compareTo(b));
      case _WatchlistSort.ltp:
        items.sort(
          (a, b) => prices.quoteOf(b).ltp.compareTo(prices.quoteOf(a).ltp),
        );
      case _WatchlistSort.changePercent:
        items.sort(
          (a, b) => prices
              .quoteOf(b)
              .changePercent
              .compareTo(prices.quoteOf(a).changePercent),
        );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final controller = services.watchlists;
    final palette = AppPalette.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final selected = controller.selected;
        final canReorder =
            _sort == _WatchlistSort.standard && _query.trim().isEmpty;

        return Scaffold(
          body: Column(
            children: [
              // Top Mini Indices Strip + Quick Actions
              BlendedHeader(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const UserAvatarMenu(),
                      const SizedBox(width: 10),
                      const Expanded(child: _WatchlistIndicesBar()),
                      const SizedBox(width: 8),
                      CircleActionButton(
                        icon: LucideIcons.listPlus,
                        tooltip: controller.canCreate
                            ? 'New watchlist'
                            : 'Limit of ${WatchlistController.maxWatchlists} reached',
                        onPressed: controller.canCreate
                            ? () => _create(context, controller)
                            : null,
                      ),
                      if (selected != null) ...[
                        const SizedBox(width: 8),
                        PopupMenuButton<_WatchlistAction>(
                          tooltip: 'Watchlist options',
                          onSelected: (action) {
                            switch (action) {
                              case _WatchlistAction.rename:
                                _rename(context, controller, selected);
                              case _WatchlistAction.delete:
                                _delete(context, controller, selected);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: _WatchlistAction.rename,
                              child: Text('Rename watchlist'),
                            ),
                            PopupMenuItem(
                              value: _WatchlistAction.delete,
                              child: Text('Delete watchlist'),
                            ),
                          ],
                          child: const IgnorePointer(
                            child: CircleActionButton(
                              icon: LucideIcons.ellipsis,
                              tooltip: 'Watchlist options',
                              onPressed: null,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      const NotificationBellButton(),
                    ],
                  ),
                ),
              ),
                // Inline Search Bar ("Search for instruments")
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search for instruments',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 18,
                        color: palette.textSecondary,
                      ),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(LucideIcons.x, size: 17),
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
                Expanded(
                  child: selected == null
                      ? EmptyState(
                          icon: LucideIcons.bookmark,
                          title: 'No watchlists',
                          message:
                              'Create a watchlist to track stocks you care about.',
                          action: FilledButton.icon(
                            onPressed: () => _create(context, controller),
                            icon: const Icon(LucideIcons.listPlus, size: 18),
                            label: const Text('Create watchlist'),
                          ),
                        )
                      : Column(
                          children: [
                            _WatchlistTabs(
                              controller: controller,
                              selectedId: selected.id,
                            ),
                            const Divider(),
                            // Sort by bar
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                              child: Row(
                                children: [
                                  PopupMenuButton<_WatchlistSort>(
                                    tooltip: 'Sort instruments',
                                    onSelected: (next) {
                                      Haptics.selection();
                                      setState(() => _sort = next);
                                    },
                                    itemBuilder: (_) => [
                                      for (final s in _WatchlistSort.values)
                                        PopupMenuItem(
                                          value: s,
                                          child: Row(
                                            children: [
                                              Expanded(child: Text(s.label)),
                                              if (s == _sort)
                                                Icon(
                                                  LucideIcons.check,
                                                  size: 16,
                                                  color: palette.accent,
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.surfaceElevated,
                                        borderRadius: BorderRadius.circular(10),
                                        border:
                                            Border.all(color: palette.border),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            LucideIcons.slidersHorizontal,
                                            size: 15,
                                            color: palette.textPrimary,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _sort == _WatchlistSort.standard
                                                ? 'Sort by'
                                                : 'Sort: ${_sort.label}',
                                            style: TextStyle(
                                              color: palette.textPrimary,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '${selected.symbols.length} instruments',
                                    style: TextStyle(
                                      color: palette.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: selected.isEmpty
                                  ? EmptyState(
                                      icon: LucideIcons.listChecks,
                                      title: '${selected.name} is empty',
                                      message:
                                          'Add stocks to see live prices here.',
                                      action: FilledButton.icon(
                                        onPressed: () => StockPickerSheet.show(
                                          context,
                                          selected.id,
                                        ),
                                        icon: const Icon(
                                          LucideIcons.plus,
                                          size: 18,
                                        ),
                                        label: const Text('Add stocks'),
                                      ),
                                    )
                                  : _buildList(
                                      context,
                                      controller,
                                      selected,
                                      _visibleSymbols(selected, services.prices),
                                      canReorder: canReorder,
                                    ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          floatingActionButton: selected == null || selected.isEmpty
              ? null
              : FloatingActionButton.extended(
                  backgroundColor: palette.surfaceElevated,
                  foregroundColor: palette.accent,
                  elevation: palette.isLight ? 2 : 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: palette.accent.withValues(alpha: 0.4),
                    ),
                  ),
                  onPressed: () => StockPickerSheet.show(context, selected.id),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: const Text('Add stocks'),
                ),
        );
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    WatchlistController controller,
    Watchlist watchlist,
    List<String> symbols, {
    required bool canReorder,
  }) {
    if (symbols.isEmpty) {
      return const EmptyState(
        icon: LucideIcons.search,
        title: 'No matching instruments',
        message: 'Try a different symbol or clear your search.',
      );
    }

    if (!canReorder) {
      return ListView.builder(
        padding: const EdgeInsets.only(bottom: 96),
        itemCount: symbols.length,
        itemBuilder: (context, index) {
          final symbol = symbols[index];
          return WatchlistRow(
            key: ValueKey('${watchlist.id}/$symbol'),
            watchlistId: watchlist.id,
            watchlistName: watchlist.name,
            symbol: symbol,
            index: index,
            showDragHandle: false,
          );
        },
      );
    }

    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: symbols.length,
      onReorder: (from, to) {
        Haptics.medium();
        controller.reorder(watchlist.id, from, to);
      },
      itemBuilder: (context, index) {
        final symbol = symbols[index];
        return WatchlistRow(
          key: ValueKey('${watchlist.id}/$symbol'),
          watchlistId: watchlist.id,
          watchlistName: watchlist.name,
          symbol: symbol,
          index: index,
        );
      },
    );
  }

  Future<void> _create(BuildContext context, WatchlistController c) async {
    final name = await WatchlistNameDialog.show(
      context,
      title: 'New watchlist',
      confirmLabel: 'Create',
      validate: c.validateName,
    );
    if (name != null && c.canCreate) c.create(name);
  }

  Future<void> _rename(
    BuildContext context,
    WatchlistController c,
    Watchlist watchlist,
  ) async {
    final name = await WatchlistNameDialog.show(
      context,
      title: 'Rename watchlist',
      confirmLabel: 'Save',
      initialName: watchlist.name,
      validate: (n) => c.validateName(n, excludingId: watchlist.id),
    );
    if (name != null && c.byId(watchlist.id) != null) {
      c.rename(watchlist.id, name);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WatchlistController c,
    Watchlist watchlist,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${watchlist.name}"?'),
        content: Text(
          watchlist.isEmpty
              ? 'This watchlist is empty.'
              : 'It contains ${watchlist.symbols.length} '
                  '${watchlist.symbols.length == 1 ? 'stock' : 'stocks'}. '
                  'Your holdings are not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) c.delete(watchlist.id);
  }
}

class _WatchlistIndicesBar extends StatelessWidget {
  const _WatchlistIndicesBar();

  @override
  Widget build(BuildContext context) {
    final specs = MarketIndexSpec.all.skip(1).take(2).toList();
    return Row(
      children: [
        for (var i = 0; i < specs.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(child: _MiniIndexCell(spec: specs[i])),
        ],
      ],
    );
  }
}

class _MiniIndexCell extends StatelessWidget {
  const _MiniIndexCell({required this.spec});

  final MarketIndexSpec spec;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final palette = AppPalette.of(context);
    final listenable = Listenable.merge([
      services.prices.watchAll(spec.constituents),
      services.history,
    ]);

    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) {
        final real = services.history.cached(spec.name, ChartRange.oneDay);
        final prev = real?.previousClose ?? spec.previousClose;
        final val = spec.computeLiveValue(services.prices, services.history);
        final change = val - prev;
        final pct = Percent.ratio(change, prev);
        final isNeg = change.isNegative;

        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            Haptics.light();
            IndexDetailScreen.open(context, spec);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        spec.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surfaceElevated,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'NSE',
                        style: TextStyle(
                          color: palette.textSecondary,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w600,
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
                    '${formatInr(val, symbol: false)}  '
                    '${formatInr(change, signed: true, symbol: false)} '
                    '(${formatPercent(pct)})',
                    style: AppText.numeric.copyWith(
                      color: isNeg ? palette.lossText : palette.gainText,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WatchlistTabs extends StatelessWidget {
  const _WatchlistTabs({required this.controller, required this.selectedId});

  final WatchlistController controller;
  final String selectedId;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final lists = controller.watchlists;

    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: lists.length,
        separatorBuilder: (_, __) => const SizedBox(width: 20),
        itemBuilder: (context, i) {
          final w = lists[i];
          final selected = w.id == selectedId;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              Haptics.selection();
              controller.select(w.id);
            },
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${w.name} · ${w.symbols.length}',
                    style: TextStyle(
                      color: selected
                          ? palette.textPrimary
                          : palette.textSecondary,
                      fontSize: 13.5,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 2.5,
                  width: selected ? 44 : 0,
                  decoration: BoxDecoration(
                    color: palette.textPrimary,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
