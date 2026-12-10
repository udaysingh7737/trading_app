import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../core/money/inr_format.dart';
import '../../core/money/money.dart';
import '../../core/persistence/json_store.dart';
import '../../market/price_store.dart';
import '../settings/settings_controller.dart';
import '../trading/portfolio_controller.dart';
import '../watchlist/watchlist_controller.dart';
import 'notification_item.dart';

/// Monitors price moves on stocks held in the user's [PortfolioController] or
/// tracked in [WatchlistController], stores in-app alert items, and triggers
/// OS-level local notifications via [FlutterLocalNotificationsPlugin].
class PriceAlertService extends ChangeNotifier {
  PriceAlertService({
    required JsonStore store,
    required PriceStore prices,
    required PortfolioController portfolio,
    required WatchlistController watchlists,
    required SettingsController settings,
    this.enablePlatformNotifications = true,
  })  : _store = store,
        _prices = prices,
        _portfolio = portfolio,
        _watchlists = watchlists,
        _settings = settings;

  static const storageKey = 'notifications.v1';
  static const int maxStoredItems = 60;
  static const Duration _cooldown = Duration(seconds: 45);

  final JsonStore _store;
  final PriceStore _prices;
  final PortfolioController _portfolio;
  final WatchlistController _watchlists;
  final SettingsController _settings;
  final bool enablePlatformNotifications;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Map<String, VoidCallback> _priceListeners = {};
  final Map<String, int> _anchorPaise = {};
  final Map<String, DateTime> _lastAlertAt = {};

  /// Holds a notification route payload (`stock:<SYMBOL>`, `wallet`, or `alerts`)
  /// until the app navigator is ready and unlocked.
  final ValueNotifier<String?> pendingRoutePayload = ValueNotifier<String?>(null);

  List<PriceNotificationItem> _items = const [];
  bool _pluginReady = false;
  bool _started = false;
  int _notifSeq = 100;

  List<PriceNotificationItem> get items => _items;
  int get unreadCount => _items.where((i) => !i.isRead).length;

  void loadAndStart() {
    _loadStored();
    if (_started) return;
    _started = true;
    _portfolio.addListener(_syncSubscriptions);
    _watchlists.addListener(_syncSubscriptions);
    _syncSubscriptions();

    if (enablePlatformNotifications) {
      unawaited(_initLocalNotifications());
    }
  }

  void _loadStored() {
    final json = _store.read(storageKey);
    if (json == null) return;
    final raw = json['items'];
    if (raw is! List) return;
    _items = List.unmodifiable([
      for (final entry in raw)
        if (entry is Map<String, dynamic>) PriceNotificationItem.fromJson(entry),
    ]);
    notifyListeners();
  }

  Future<void> _initLocalNotifications() async {
    try {
      const androidInit = AndroidInitializationSettings('@drawable/ic_stat_trading');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (details) =>
            _handleNotificationPayload(details.payload),
      );
      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _handleNotificationPayload(launchDetails?.notificationResponse?.payload);
      }
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _pluginReady = true;
    } catch (e) {
      debugPrint('PriceAlertService: local notifications unavailable ($e)');
    }
  }

  void _handleNotificationPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    pendingRoutePayload.value = payload;
  }

  String? consumePendingRoutePayload() {
    final value = pendingRoutePayload.value;
    if (value != null) {
      pendingRoutePayload.value = null;
    }
    return value;
  }

  Set<String> _trackedSymbols() {
    final tracked = <String>{..._portfolio.holdings.keys};
    for (final w in _watchlists.watchlists) {
      tracked.addAll(w.symbols);
    }
    return tracked;
  }

  void _syncSubscriptions() {
    final wanted = _trackedSymbols();
    final existing = _priceListeners.keys.toList();
    for (final symbol in existing) {
      if (!wanted.contains(symbol)) {
        final listener = _priceListeners.remove(symbol);
        if (listener != null && _prices.isKnown(symbol)) {
          _prices.watch(symbol).removeListener(listener);
        }
        _anchorPaise.remove(symbol);
      }
    }

    for (final symbol in wanted) {
      if (_priceListeners.containsKey(symbol) || !_prices.isKnown(symbol)) {
        continue;
      }
      _anchorPaise[symbol] = _prices.quoteOf(symbol).ltp.paise;
      void onTick() => _onSymbolTick(symbol);
      _priceListeners[symbol] = onTick;
      _prices.watch(symbol).addListener(onTick);
    }
  }

  void _onSymbolTick(String symbol) {
    if (!_settings.alertsEnabled) return;
    final quote = _prices.quoteOf(symbol);
    final current = quote.ltp.paise;
    final anchor = _anchorPaise[symbol] ?? current;
    if (anchor <= 0) return;

    final moveBps = divRoundHalfAway((current - anchor).abs() * 10000, anchor);
    if (moveBps < _settings.alertThresholdBps) return;

    final now = DateTime.now();
    final lastAt = _lastAlertAt[symbol];
    if (lastAt != null && now.difference(lastAt) < _cooldown) return;

    _anchorPaise[symbol] = current;
    _lastAlertAt[symbol] = now;

    final inPortfolio = _portfolio.holdings.containsKey(symbol);
    final source =
        inPortfolio ? NotificationSource.portfolio : NotificationSource.watchlist;
    final pct = Percent.ratio(Money.paise(current - anchor), Money.paise(anchor));
    final up = current >= anchor;
    final directionWord = up ? 'up' : 'down';
    final title = '$symbol $directionWord ${formatPercent(pct)}';
    final body =
        '${source.label} stock moved to ${formatInr(quote.ltp)} '
        '(day ${formatPercent(quote.changePercent)}).';

    _pushAlert(
      PriceNotificationItem(
        id: 'ALT_${now.microsecondsSinceEpoch}',
        source: source,
        symbol: symbol,
        title: title,
        body: body,
        price: quote.ltp,
        changePercent: pct,
        timestamp: now,
      ),
      fireOsNotification: true,
    );
  }

  /// Adds an activity alert (e.g. executed order or wallet deposit) to the
  /// notification center.
  void recordActivity({
    required NotificationSource source,
    required String title,
    required String body,
    String? symbol,
    Money? price,
    bool fireOsNotification = false,
  }) {
    final now = DateTime.now();
    _pushAlert(
      PriceNotificationItem(
        id: 'ACT_${now.microsecondsSinceEpoch}',
        source: source,
        symbol: symbol,
        title: title,
        body: body,
        price: price,
        timestamp: now,
      ),
      fireOsNotification: fireOsNotification,
    );
  }

  /// Fires a sample price alert immediately so users can test notifications.
  void sendTestAlert() {
    final heldSymbol = _portfolio.holdings.keys.firstOrNull;
    final symbol = heldSymbol ??
        (_watchlists.selected?.symbols.firstOrNull ?? 'RELIANCE');
    final quote = _prices.quoteOf(symbol);
    final source = heldSymbol != null
        ? NotificationSource.portfolio
        : NotificationSource.watchlist;
    final now = DateTime.now();

    _pushAlert(
      PriceNotificationItem(
        id: 'TST_${now.microsecondsSinceEpoch}',
        source: source,
        symbol: symbol,
        title: '$symbol price alert',
        body:
            '${source.label} stock trading at ${formatInr(quote.ltp)} '
            '(${formatPercent(quote.changePercent)} today).',
        price: quote.ltp,
        changePercent: quote.changePercent,
        timestamp: now,
      ),
      fireOsNotification: true,
    );
  }

  void _pushAlert(
    PriceNotificationItem item, {
    required bool fireOsNotification,
  }) {
    _items = List.unmodifiable([item, ..._items].take(maxStoredItems));
    _persist();
    if (fireOsNotification && enablePlatformNotifications && _pluginReady) {
      unawaited(_showOsNotification(item));
    }
  }

  Future<void> _showOsNotification(PriceNotificationItem item) async {
    try {
      const androidDetails = AndroidNotificationDetails(
        'price_alerts',
        'Stock Price Alerts',
        channelDescription:
            'Real-time price change notifications for portfolio and watchlist stocks',
        icon: '@drawable/ic_stat_trading',
        color: Color(0xFF10B981),
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        importance: Importance.high,
        priority: Priority.high,
      );
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentBadge: true,
        presentSound: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
        macOS: darwinDetails,
      );
      final payload = item.symbol != null
          ? 'stock:${item.symbol}'
          : (item.source == NotificationSource.wallet ? 'wallet' : 'alerts');
      _notifSeq++;
      await _plugin.show(
        id: _notifSeq,
        title: item.title,
        body: item.body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (e) {
      debugPrint('PriceAlertService: failed to show notification ($e)');
    }
  }

  void markRead(String id) {
    var changed = false;
    final next = [
      for (final item in _items)
        if (item.id == id && !item.isRead)
          () {
            changed = true;
            return item.copyWith(isRead: true);
          }()
        else
          item,
    ];
    if (!changed) return;
    _items = List.unmodifiable(next);
    _persist();
  }

  void markAllRead() {
    if (unreadCount == 0) return;
    _items = List.unmodifiable([
      for (final item in _items) item.copyWith(isRead: true),
    ]);
    _persist();
  }

  void clearAll() {
    if (_items.isEmpty) return;
    _items = const [];
    _persist();
  }

  void _persist() {
    notifyListeners();
    unawaited(_store.write(storageKey, {
      'items': [for (final item in _items) item.toJson()],
    }));
  }

  @override
  void dispose() {
    _portfolio.removeListener(_syncSubscriptions);
    _watchlists.removeListener(_syncSubscriptions);
    for (final entry in _priceListeners.entries) {
      if (_prices.isKnown(entry.key)) {
        _prices.watch(entry.key).removeListener(entry.value);
      }
    }
    _priceListeners.clear();
    super.dispose();
  }
}
