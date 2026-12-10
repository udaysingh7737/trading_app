import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/app_services.dart';
import '../../../app/theme.dart';
import '../../../core/money/inr_format.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/company_logo.dart';
import '../../../core/widgets/haptics.dart';
import '../../settings/ui/settings_screen.dart';
import '../../trading/ui/order_history_screen.dart';
import '../../trading/ui/order_ticket_screen.dart';
import '../notification_item.dart';

enum _AlertFilter {
  all('All'),
  portfolio('Portfolio'),
  watchlist('Watchlist'),
  activity('Activity');

  const _AlertFilter(this.label);
  final String label;
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
      );

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  _AlertFilter _filter = _AlertFilter.all;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final alerts = services.alerts;
    final palette = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Alerts & Notifications'),
        actions: [
          ListenableBuilder(
            listenable: alerts,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (alerts.unreadCount > 0)
                  IconButton(
                    icon: const Icon(LucideIcons.listChecks, size: 20),
                    tooltip: 'Mark all read',
                    onPressed: () {
                      Haptics.selection();
                      alerts.markAllRead();
                    },
                  ),
                IconButton(
                  icon: const Icon(LucideIcons.bellRing, size: 19),
                  tooltip: 'Send test alert',
                  onPressed: () {
                    Haptics.medium();
                    alerts.sendTestAlert();
                  },
                ),
                IconButton(
                  icon: const Icon(LucideIcons.settings, size: 19),
                  tooltip: 'Settings',
                  onPressed: () {
                    Haptics.light();
                    SettingsScreen.open(context);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: alerts,
        builder: (context, _) {
          final all = alerts.items;
          final filtered = switch (_filter) {
            _AlertFilter.all => all,
            _AlertFilter.portfolio => all
                .where((i) => i.source == NotificationSource.portfolio)
                .toList(),
            _AlertFilter.watchlist => all
                .where((i) => i.source == NotificationSource.watchlist)
                .toList(),
            _AlertFilter.activity => all
                .where(
                  (i) =>
                      i.source == NotificationSource.order ||
                      i.source == NotificationSource.wallet,
                )
                .toList(),
          };

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in _AlertFilter.values)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  label: Text(f.label),
                                  selected: _filter == f,
                                  selectedColor: AppColors.accentGlow
                                      .withValues(alpha: 0.2),
                                  backgroundColor: palette.surface,
                                  side: BorderSide(
                                    color: _filter == f
                                        ? palette.accent.withValues(alpha: 0.45)
                                        : palette.border,
                                  ),
                                  labelStyle: TextStyle(
                                    color: _filter == f
                                        ? palette.accent
                                        : palette.textPrimary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (_) {
                                    Haptics.selection();
                                    setState(() => _filter = f);
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    if (all.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          Haptics.selection();
                          alerts.clearAll();
                        },
                        child: Text(
                          'Clear',
                          style: TextStyle(
                            color: palette.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: filtered.isEmpty
                    ? EmptyState(
                        icon: LucideIcons.bell,
                        title: 'No price alerts yet',
                        message:
                            'You will receive local & in-app notifications when '
                            'stocks in your portfolio or watchlists move by '
                            '${(services.settings.alertThresholdBps / 100).toStringAsFixed(2)}%+.',
                        action: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accentGlow,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            Haptics.medium();
                            alerts.sendTestAlert();
                          },
                          icon: const Icon(LucideIcons.bellRing, size: 18),
                          label: const Text('Send sample alert'),
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(),
                        itemBuilder: (context, i) => _AlertTile(
                          item: filtered[i],
                          onTap: () {
                            Haptics.light();
                            alerts.markRead(filtered[i].id);
                            final sym = filtered[i].symbol;
                            if (sym != null) {
                              OrderTicketScreen.open(context, sym);
                            } else if (filtered[i].source ==
                                NotificationSource.wallet) {
                              OrderHistoryScreen.open(context);
                            }
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  const _AlertTile({required this.item, required this.onTap});

  final PriceNotificationItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isNeg = item.changePercent?.isNegative ?? false;
    final tagColor = switch (item.source) {
      NotificationSource.portfolio => AppColors.accentGlow,
      NotificationSource.watchlist => const Color(0xFF3B82F6),
      NotificationSource.order => isNeg ? AppColors.loss : AppColors.gain,
      NotificationSource.wallet => AppColors.accentGlow,
    };

    return InkWell(
      onTap: onTap,
      child: Container(
        color: item.isRead
            ? Colors.transparent
            : AppColors.accentGlow.withValues(alpha: 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.symbol != null)
              CompanyLogo(symbol: item.symbol!, size: 36)
            else
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tagColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.wallet,
                  size: 18,
                  color: tagColor,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tagColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.source.label.toUpperCase(),
                          style: TextStyle(
                            color: tagColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          formatDateTime(item.timestamp),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.numeric.copyWith(
                            color: palette.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                      if (!item.isRead)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.accent,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    item.title,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.body,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
