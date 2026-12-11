import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/widgets/haptics.dart';
import '../features/holdings/ui/holdings_screen.dart';
import '../features/mutual_funds/ui/mutual_funds_screen.dart';
import '../features/watchlist/ui/watchlist_screen.dart';
import '../market/instrument.dart';
import '../market/market_feed.dart';
import '../market/ui/markets_screen.dart';
import 'animated_nav_icon.dart';
import 'app_services.dart';
import 'theme.dart';

/// Bottom-navigation shell.
///
/// Tabs are *not* kept alive in an IndexedStack: off-screen tabs would keep
/// rebuilding on every tick for nothing. Because prices live in the
/// PriceStore (not in widgets), a tab is always current when re-entered.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  bool _precached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    final services = AppScope.of(context);
    if (services.feed.status.value == FeedStatus.live) {
      for (final instrument in Instruments.all) {
        precacheImage(
          CachedNetworkImageProvider(instrument.logoUrl),
          context,
        ).catchError((_) {});
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final currentTab = services.currentTab;
    return ValueListenableBuilder<HomeTab>(
      valueListenable: currentTab,
      builder: (context, tab, _) => Scaffold(
        body: switch (tab) {
          HomeTab.markets => const MarketsScreen(),
          HomeTab.holdings => const HoldingsScreen(),
          HomeTab.mutualFunds => const MutualFundsScreen(),
          HomeTab.watchlist => const WatchlistScreen(),
        },
        bottomNavigationBar: _TradingNavBar(
          selected: tab,
          onSelected: (next) {
            Haptics.selection();
            currentTab.value = next;
          },
        ),
      ),
    );
  }
}

class _TradingNavBar extends StatelessWidget {
  const _TradingNavBar({
    required this.selected,
    required this.onSelected,
  });

  final HomeTab selected;
  final ValueChanged<HomeTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.navBar,
        border: Border(
          top: BorderSide(
            color: palette.border.withValues(
              alpha: palette.isLight ? 0.8 : 0.55,
            ),
            width: 0.75,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                _NavItem(
                  tab: HomeTab.markets,
                  label: 'Markets',
                  selected: selected == HomeTab.markets,
                  onTap: () => onSelected(HomeTab.markets),
                ),
                _NavItem(
                  tab: HomeTab.holdings,
                  label: 'Portfolio',
                  selected: selected == HomeTab.holdings,
                  onTap: () => onSelected(HomeTab.holdings),
                ),
                _NavItem(
                  tab: HomeTab.mutualFunds,
                  label: 'MFs',
                  selected: selected == HomeTab.mutualFunds,
                  onTap: () => onSelected(HomeTab.mutualFunds),
                ),
                _NavItem(
                  tab: HomeTab.watchlist,
                  label: 'Watchlist',
                  selected: selected == HomeTab.watchlist,
                  onTap: () => onSelected(HomeTab.watchlist),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final HomeTab tab;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final fg = selected ? palette.accent : palette.textSecondary;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: palette.accent.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        child: SizedBox.expand(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: 48,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: selected
                      ? palette.accent.withValues(
                          alpha: palette.isLight ? 0.13 : 0.14,
                        )
                      : Colors.transparent,
                ),
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  scale: selected ? 1.05 : 1.0,
                  child: AnimatedNavIcon(
                    tab: tab,
                    selected: selected,
                    color: fg,
                    size: 20,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 0.1,
                  height: 1.2,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
