import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../app/app_services.dart';
import '../market_feed.dart';
import '../mock_market_feed.dart';
import 'markets_screen.dart' show formatRate;

/// Debug controls for the mock feed: tick rate, pause/resume, and resetting
/// the demo wallet.
class FeedSettingsSheet extends StatelessWidget {
  const FeedSettingsSheet({super.key});

  static Future<void> show(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => const FeedSettingsSheet(),
      );

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final feed = services.feed;
    final theme = Theme.of(context);
    final symbolCount = services.prices.symbols.length;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Market feed (debug)', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text('Ticks per second, per stock', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            ValueListenableBuilder<double>(
              valueListenable: feed.ticksPerSecondPerSymbol,
              builder: (context, rate, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final preset in FeedConfig.presets)
                        ChoiceChip(
                          label: Text(formatRate(preset)),
                          selected: preset == rate,
                          onSelected: (_) =>
                              feed.setTicksPerSecondPerSymbol(preset),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '≈ ${formatRate(rate * symbolCount)} ticks/s across '
                    '$symbolCount stocks. 5+ per stock is a stress test.',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<FeedStatus>(
              valueListenable: feed.status,
              builder: (context, status, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Feed running'),
                subtitle: const Text('Pause to freeze all prices'),
                value: status == FeedStatus.live,
                onChanged: (on) {
                  if (on) {
                    feed.start();
                  } else {
                    feed.pause();
                  }
                },
              ),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.rotateCcw, size: 20),
              title: const Text('Reset wallet & holdings'),
              subtitle: const Text('Restore ₹10,00,000 cash, clear orders'),
              onTap: () => _confirmReset(context, services),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, AppServices services) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset portfolio?'),
        content: const Text(
          'This clears all holdings and order history and restores the '
          'starting balance. Watchlists are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    services.portfolio.reset();
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Portfolio reset')));
  }
}
