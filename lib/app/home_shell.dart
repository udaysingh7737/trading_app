import 'package:flutter/material.dart';

import '../features/holdings/ui/holdings_screen.dart';
import '../features/watchlist/ui/watchlist_screen.dart';
import '../market/ui/markets_screen.dart';
import 'app_services.dart';

/// Bottom-navigation shell.
///
/// Tabs are *not* kept alive in an IndexedStack: off-screen tabs would keep
/// rebuilding on every tick for nothing. Because prices live in the
/// PriceStore (not in widgets), a tab is always current when re-entered.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final currentTab = AppScope.of(context).currentTab;
    return ValueListenableBuilder<HomeTab>(
      valueListenable: currentTab,
      builder: (context, tab, _) => Scaffold(
        body: switch (tab) {
          HomeTab.watchlist => const WatchlistScreen(),
          HomeTab.markets => const MarketsScreen(),
          HomeTab.holdings => const HoldingsScreen(),
        },
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab.index,
          onDestinationSelected: (i) => currentTab.value = HomeTab.values[i],
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.bookmark_border),
              selectedIcon: Icon(Icons.bookmark),
              label: 'Watchlist',
            ),
            NavigationDestination(
              icon: Icon(Icons.show_chart),
              label: 'Markets',
            ),
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'Holdings',
            ),
          ],
        ),
      ),
    );
  }
}
