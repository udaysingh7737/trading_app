import 'package:flutter/material.dart';

import '../../../app/app_services.dart';
import '../../../core/widgets/common.dart';
import '../watchlist.dart';
import '../watchlist_controller.dart';
import 'stock_picker_sheet.dart';
import 'watchlist_name_dialog.dart';
import 'watchlist_row.dart';

enum _WatchlistAction { rename, delete }

/// Multiple watchlists as chips; the selected one is a reorderable list.
///
/// This screen rebuilds only on *structural* changes (create, rename,
/// reorder, add/remove). Price ticks are handled inside each row.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).watchlists;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final selected = controller.selected;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Watchlists'),
            actions: [
              IconButton(
                tooltip: controller.canCreate
                    ? 'New watchlist'
                    : 'Limit of ${WatchlistController.maxWatchlists} reached',
                icon: const Icon(Icons.playlist_add),
                onPressed: controller.canCreate
                    ? () => _create(context, controller)
                    : null,
              ),
              if (selected != null)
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
                ),
            ],
          ),
          body: selected == null
              ? EmptyState(
                  icon: Icons.bookmarks_outlined,
                  title: 'No watchlists',
                  message: 'Create a watchlist to track stocks you care about.',
                  action: FilledButton.icon(
                    onPressed: () => _create(context, controller),
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('Create watchlist'),
                  ),
                )
              : Column(
                  children: [
                    _WatchlistChips(controller: controller, selectedId: selected.id),
                    const Divider(),
                    Expanded(
                      child: selected.isEmpty
                          ? EmptyState(
                              icon: Icons.playlist_add_check,
                              title: '${selected.name} is empty',
                              message: 'Add stocks to see live prices here.',
                              action: FilledButton.icon(
                                onPressed: () =>
                                    StockPickerSheet.show(context, selected.id),
                                icon: const Icon(Icons.add),
                                label: const Text('Add stocks'),
                              ),
                            )
                          : _WatchlistList(
                              controller: controller,
                              watchlist: selected,
                            ),
                    ),
                  ],
                ),
          floatingActionButton: selected == null || selected.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => StockPickerSheet.show(context, selected.id),
                  icon: const Icon(Icons.add),
                  label: const Text('Add stocks'),
                ),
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

class _WatchlistChips extends StatelessWidget {
  const _WatchlistChips({required this.controller, required this.selectedId});

  final WatchlistController controller;
  final String selectedId;

  @override
  Widget build(BuildContext context) {
    final lists = controller.watchlists;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: lists.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final w = lists[i];
          return ChoiceChip(
            label: Text('${w.name} · ${w.symbols.length}'),
            selected: w.id == selectedId,
            onSelected: (_) => controller.select(w.id),
          );
        },
      ),
    );
  }
}

class _WatchlistList extends StatelessWidget {
  const _WatchlistList({required this.controller, required this.watchlist});

  final WatchlistController controller;
  final Watchlist watchlist;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          child: Text(
            'Tap to trade · drag ≡ to reorder · swipe left to remove',
            style: theme.textTheme.labelSmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: watchlist.symbols.length,
            onReorder: (from, to) => controller.reorder(watchlist.id, from, to),
            itemBuilder: (context, index) {
              final symbol = watchlist.symbols[index];
              // Keyed by watchlist + symbol: after a reorder Flutter moves the
              // existing row (and its price subscription) with the item, so a
              // row can never show another symbol's ticks.
              return WatchlistRow(
                key: ValueKey('${watchlist.id}/$symbol'),
                watchlistId: watchlist.id,
                watchlistName: watchlist.name,
                symbol: symbol,
                index: index,
              );
            },
          ),
        ),
      ],
    );
  }
}
