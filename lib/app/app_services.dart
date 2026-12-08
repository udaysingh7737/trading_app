import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/persistence/json_store.dart';
import '../features/trading/portfolio_controller.dart';
import '../features/trading/portfolio_repository.dart';
import '../features/watchlist/watchlist_controller.dart';
import '../features/watchlist/watchlist_repository.dart';
import '../market/instrument.dart';
import '../market/market_feed.dart';
import '../market/mock_market_feed.dart';
import '../market/price_store.dart';

enum HomeTab { watchlist, markets, holdings }

/// App-wide singletons, created once at startup (composition root).
class AppServices {
  AppServices({
    required this.feed,
    required this.prices,
    required this.watchlists,
    required this.portfolio,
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
    final services = AppServices(
      feed: marketFeed,
      prices: prices,
      watchlists: WatchlistController(
        repository: WatchlistRepository(store),
        isKnownSymbol: prices.isKnown,
      )..load(),
      portfolio: PortfolioController(
        repository: PortfolioRepository(store),
        prices: prices,
      )..load(),
    );
    if (startFeed) marketFeed.start();
    return services;
  }

  final MarketFeed feed;
  final PriceStore prices;
  final WatchlistController watchlists;
  final PortfolioController portfolio;

  /// Lets any screen (e.g. order confirmation) switch the bottom tab.
  final ValueNotifier<HomeTab> currentTab = ValueNotifier(HomeTab.watchlist);

  void dispose() {
    feed.dispose();
    prices.dispose();
    watchlists.dispose();
    portfolio.dispose();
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
