import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../features/notifications/ui/notifications_screen.dart';
import '../features/settings/ui/settings_screen.dart';
import '../core/widgets/common.dart';
import '../core/widgets/haptics.dart';
import 'app_services.dart';
import 'theme.dart';

/// App-bar notification bell with live unread badge count.
class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key});

  @override
  Widget build(BuildContext context) {
    final alerts = AppScope.of(context).alerts;
    return ListenableBuilder(
      listenable: alerts,
      builder: (context, _) {
        final unread = alerts.unreadCount;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            CircleActionButton(
              icon: LucideIcons.bell,
              tooltip: 'Alerts',
              onPressed: () {
                Haptics.light();
                NotificationsScreen.open(context);
              },
            ),
            if (unread > 0)
              Positioned(
                right: -2,
                top: -2,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.loss,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppPalette.of(context).background,
                        width: 1.5,
                      ),
                    ),
                    constraints: const BoxConstraints(minWidth: 18),
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

enum _AvatarMenuAction { settings, support, privacy, lock }

/// Circular user avatar button that opens a quick account/settings menu.
class UserAvatarMenu extends StatelessWidget {
  const UserAvatarMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final settings = services.settings;
    final palette = AppPalette.of(context);

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final profile = settings.profile;
        return PopupMenuButton<_AvatarMenuAction>(
          tooltip: 'Account & Settings',
          offset: const Offset(0, 46),
          onSelected: (action) {
            Haptics.selection();
            switch (action) {
              case _AvatarMenuAction.settings:
                SettingsScreen.open(context);
              case _AvatarMenuAction.support:
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const SupportFormScreen(),
                  ),
                );
              case _AvatarMenuAction.privacy:
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PrivacyPolicyScreen(),
                  ),
                );
              case _AvatarMenuAction.lock:
                settings.lockNow();
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              enabled: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    profile.name,
                    style: TextStyle(
                      color: palette.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  Text(
                    profile.email,
                    style: TextStyle(
                      color: palette.textSecondary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: _AvatarMenuAction.settings,
              child: Row(
                children: [
                  Icon(LucideIcons.settings, size: 18),
                  SizedBox(width: 10),
                  Text('Settings'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: _AvatarMenuAction.support,
              child: Row(
                children: [
                  Icon(LucideIcons.helpCircle, size: 18),
                  SizedBox(width: 10),
                  Text('Help & Support'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: _AvatarMenuAction.privacy,
              child: Row(
                children: [
                  Icon(LucideIcons.info, size: 18),
                  SizedBox(width: 10),
                  Text('Privacy & About'),
                ],
              ),
            ),
            if (settings.appLockEnabled && settings.hasPin) ...[
              const PopupMenuDivider(),
              PopupMenuItem(
                value: _AvatarMenuAction.lock,
                child: Row(
                  children: [
                    Icon(LucideIcons.lock,
                        size: 18, color: palette.lossText),
                    const SizedBox(width: 10),
                    Text(
                      'Lock App',
                      style: TextStyle(color: palette.lossText),
                    ),
                  ],
                ),
              ),
            ],
          ],
          child: Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.accentGlow.withValues(alpha: 0.28),
                  const Color(0xFF1D4ED8).withValues(alpha: 0.28),
                ],
              ),
              border: Border.all(
                color: palette.accent.withValues(alpha: 0.45),
                width: 1.2,
              ),
            ),
            child: Text(
              profile.initials,
              style: TextStyle(
                color: palette.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        );
      },
    );
  }
}
