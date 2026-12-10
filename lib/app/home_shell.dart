import 'dart:ui' show ImageFilter;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/widgets/haptics.dart';
import '../features/holdings/ui/holdings_screen.dart';
import '../features/mutual_funds/ui/mutual_funds_screen.dart';
import '../features/watchlist/ui/watchlist_screen.dart';
import '../market/instrument.dart';
import '../market/market_feed.dart';
import '../market/ui/markets_screen.dart';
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
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.background.withValues(alpha: 0.0),
            palette.background.withValues(alpha: 0.92),
            palette.background,
          ],
          stops: const [0.0, 0.38, 1.0],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                height: 64,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      palette.surface.withValues(
                        alpha: palette.isLight ? 0.90 : 0.82,
                      ),
                      palette.navBar.withValues(
                        alpha: palette.isLight ? 0.96 : 0.92,
                      ),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: palette.border.withValues(alpha: 0.8),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: palette.isLight ? 0.08 : 0.35,
                      ),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    _NavItem(
                      label: 'Markets',
                      icon: LucideIcons.trendingUp,
                      selectedIcon: LucideIcons.trendingUp,
                      selected: selected == HomeTab.markets,
                      onTap: () => onSelected(HomeTab.markets),
                    ),
                    _NavItem(
                      label: 'Portfolio',
                      icon: LucideIcons.wallet,
                      selectedIcon: LucideIcons.wallet,
                      selected: selected == HomeTab.holdings,
                      onTap: () => onSelected(HomeTab.holdings),
                    ),
                    _NavItem(
                      label: 'MFs',
                      icon: LucideIcons.pieChart,
                      selectedIcon: LucideIcons.pieChart,
                      selected: selected == HomeTab.mutualFunds,
                      onTap: () => onSelected(HomeTab.mutualFunds),
                    ),
                    _NavItem(
                      label: 'Watchlist',
                      icon: LucideIcons.bookmark,
                      selectedIcon: LucideIcons.bookmark,
                      selected: selected == HomeTab.watchlist,
                      onTap: () => onSelected(HomeTab.watchlist),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final fg = selected ? palette.accent : palette.textSecondary;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 52,
              height: 32,
              alignment: Alignment.center,
              decoration: selected
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: RadialGradient(
                        radius: 0.95,
                        colors: [
                          AppColors.accentGlow.withValues(alpha: 0.32),
                          AppColors.accentGlow.withValues(alpha: 0.10),
                        ],
                      ),
                      border: Border.all(
                        color: palette.accent.withValues(alpha: 0.40),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.accentGlow.withValues(alpha: 0.22),
                          blurRadius: 12,
                        ),
                      ],
                    )
                  : null,
              child: Icon(
                selected ? selectedIcon : icon,
                size: 22,
                color: fg,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: fg,
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
