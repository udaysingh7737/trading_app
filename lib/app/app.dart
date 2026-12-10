import 'package:flutter/material.dart';

import '../features/notifications/ui/notifications_screen.dart';
import '../features/settings/ui/pin_lock_screen.dart';
import '../features/trading/ui/order_history_screen.dart';
import '../features/trading/ui/order_ticket_screen.dart';
import '../market/market_feed.dart';
import 'app_services.dart';
import 'home_shell.dart';
import 'splash_screen.dart';
import 'theme.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({
    super.key,
    required this.services,
    this.showSplash,
  });

  final AppServices services;
  final bool? showSplash;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

/// Pauses the feed while the app is in the background (saves battery and
/// avoids a burst of stale work on resume), without overriding a pause the
/// user chose themselves in the debug sheet.
class _TradingAppState extends State<TradingApp> with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _pausedByLifecycle = false;
  late bool _splashDone = !(widget.showSplash ??
      widget.services.feed.status.value == FeedStatus.live);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.services.alerts.pendingRoutePayload.addListener(_scheduleRouteFlush);
    widget.services.settings.addListener(_scheduleRouteFlush);
    _scheduleRouteFlush();
  }

  void _scheduleRouteFlush() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushPendingNotificationRoute();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _flushPendingNotificationRoute() {
    if (!mounted || !_splashDone || widget.services.settings.isLocked) return;
    final nav = _navigatorKey.currentState;
    if (nav == null) return;
    final payload = widget.services.alerts.consumePendingRoutePayload();
    if (payload == null) return;

    if (payload.startsWith('stock:')) {
      final symbol = payload.substring('stock:'.length);
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => OrderTicketScreen(symbol: symbol),
        ),
      );
    } else if (payload == 'wallet') {
      widget.services.currentTab.value = HomeTab.holdings;
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const OrderHistoryScreen(),
        ),
      );
    } else if (payload == 'alerts') {
      nav.push(
        MaterialPageRoute<void>(
          builder: (_) => const NotificationsScreen(),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final feed = widget.services.feed;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        if (feed.status.value == FeedStatus.live) {
          feed.pause();
          _pausedByLifecycle = true;
        }
      case AppLifecycleState.resumed:
        if (_pausedByLifecycle) {
          _pausedByLifecycle = false;
          feed.start();
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    widget.services.alerts.pendingRoutePayload
        .removeListener(_scheduleRouteFlush);
    widget.services.settings.removeListener(_scheduleRouteFlush);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.services.settings;

    return AppScope(
      services: widget.services,
      child: ListenableBuilder(
        listenable: settings,
        builder: (context, _) {
          final Widget home = !_splashDone
              ? SplashScreen(
                  key: const ValueKey('splash'),
                  onFinished: () {
                    if (!mounted) return;
                    setState(() => _splashDone = true);
                    _scheduleRouteFlush();
                  },
                )
              : const HomeShell(key: ValueKey('home'));

          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: '021 Trade',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(settings.themeMode),
            home: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: home,
            ),
            builder: (context, child) => Stack(
              children: [
                if (child != null) child,
                if (_splashDone && settings.isLocked)
                  const Positioned.fill(
                    child: PinLockScreen(key: ValueKey('pin_overlay')),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
