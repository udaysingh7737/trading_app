import 'package:flutter/material.dart';

import '../market/market_feed.dart';
import 'app_services.dart';
import 'home_shell.dart';
import 'theme.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({super.key, required this.services});

  final AppServices services;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

/// Pauses the feed while the app is in the background (saves battery and
/// avoids a burst of stale work on resume), without overriding a pause the
/// user chose themselves in the debug sheet.
class _TradingAppState extends State<TradingApp> with WidgetsBindingObserver {
  bool _pausedByLifecycle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: widget.services,
      child: MaterialApp(
        title: 'Trading App',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const HomeShell(),
      ),
    );
  }
}
