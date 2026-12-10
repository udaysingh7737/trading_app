import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/persistence/json_store.dart';
import '../features/mutual_funds/mutual_fund_controller.dart';
import '../features/notifications/price_alert_service.dart';
import '../features/settings/settings_controller.dart';
import '../features/trading/portfolio_controller.dart';
import '../features/trading/portfolio_repository.dart';
import '../features/watchlist/watchlist_controller.dart';
import '../features/watchlist/watchlist_repository.dart';
import '../market/instrument.dart';
import '../market/market_feed.dart';
import '../market/market_history_service.dart';
import '../market/mock_market_feed.dart';
import '../market/price_store.dart';

enum HomeTab { markets, holdings, mutualFunds, watchlist }

/// App-wide singletons, created once at startup (composition root).
class AppServices {
  AppServices({
    required this.feed,
    required this.prices,
    required this.history,
    required this.watchlists,
    required this.portfolio,
    required this.mutualFunds,
    required this.settings,
    required this.alerts,
  });

  /// Wires everything together and restores persisted state.
  factory AppServices.create(
    SharedPreferences prefs, {
    MarketFeed? feed,
    bool startFeed = true,
  }) {
    final store = JsonStore(prefs);
    final marketFeed = feed ?? MockMarketFeed(instruments: Instruments.all);
    final prices = PriceStore(feed: marketFeed);
    final history = MarketHistoryService(prices: prices, feed: marketFeed);
    final watchlists = WatchlistController(
      repository: WatchlistRepository(store),
      isKnownSymbol: prices.isKnown,
    )..load();
    final portfolio = PortfolioController(
      repository: PortfolioRepository(store),
      prices: prices,
    )..load();
    final mutualFunds = MutualFundController(
      store: store,
      portfolio: portfolio,
    )..load();
    final settings = SettingsController(store)..load();
    final alerts = PriceAlertService(
      store: store,
      prices: prices,
      portfolio: portfolio,
      watchlists: watchlists,
      settings: settings,
      enablePlatformNotifications: startFeed,
    )..loadAndStart();

    final services = AppServices(
      feed: marketFeed,
      prices: prices,
      history: history,
      watchlists: watchlists,
      portfolio: portfolio,
      mutualFunds: mutualFunds,
      settings: settings,
      alerts: alerts,
    );
    if (startFeed) {
      marketFeed.start();
      unawaited(history.bootstrapAll());
    }
    return services;
  }

  final MarketFeed feed;
  final PriceStore prices;
  final MarketHistoryService history;
  final WatchlistController watchlists;
  final PortfolioController portfolio;
  final MutualFundController mutualFunds;
  final SettingsController settings;
  final PriceAlertService alerts;

  /// Lets any screen (e.g. order confirmation) switch the bottom tab.
  /// Defaults to the first tab: Markets.
  final ValueNotifier<HomeTab> currentTab = ValueNotifier(HomeTab.markets);

  void dispose() {
    feed.dispose();
    prices.dispose();
    history.dispose();
    watchlists.dispose();
    portfolio.dispose();
    mutualFunds.dispose();
    settings.dispose();
    alerts.dispose();
    currentTab.dispose();
  }
}

/// Makes [AppServices] available to the widget tree.
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope found in context');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) =>
      services != oldWidget.services;
}
