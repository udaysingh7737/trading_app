# 021 Trade (Flutter)

A simulated Indian equities and mutual funds trading app built with Flutter: a live market overview driven by a configurable mock real-time feed, multi-watchlist management, a live-priced Buy/Sell ticket with order validation and charges breakdown, and a holdings portfolio with real-time P&L. Runs completely locally with no backend required.

**Stocks:** `RELIANCE, TCS, INFY, HDFCBANK, ICICIBANK, SBIN, ITC, LT, BHARTIARTL, AXISBANK`

## Run

Requires Flutter (stable channel, Dart SDK `^3.5.0`).

```bash
flutter pub get && flutter run
```

No external backend or API keys are required. You start with **₹10,00,000** in simulated cash on first launch.

### Analyze & Test

```bash
flutter analyze
flutter test
```

### Tick Rate & Stress Testing

Default rate is **2 ticks/sec per stock** (**20 ticks/sec** total across all 10 stocks). You can adjust it anytime:

- **In-app:** **Markets** tab → sliders button (top right) → pick `0.5`, `1`, `2`, `5`, `10`, or `20` ticks/sec per stock (`20/s × 10 = 200 ticks/sec` stress mode), pause/resume the feed, or reset the wallet.
- **At build time:** `flutter run --dart-define=TICK_RATE=10`
- **In code:** `FeedConfig` in `lib/market/mock_market_feed.dart`

The Markets status pill displays both the configured rate and the measured `ticks/s` applied by `PriceStore`.

## Core Assignment & App Features

| Area | Highlights |
|---|---|
| **Markets** | Indices (`SENSEX`, `NIFTY 50`, `BANK NIFTY` with read-only interactive `IndexDetailScreen`), live `FeedStatusBar`, search, sort, company logos, live sparklines, and green/red `PriceFlash` LTP updates across all 10 stocks. |
| **Portfolio (Holdings)** | Live aggregate summary (Invested, Current Value, Total P&L in ₹ & %, Available Cash), Wallet Top-Up sheet, Order History & Transaction Details, sort by P&L (default descending), Value, or Symbol, empty state, and per-holding real-time P&L cards. |
| **Buy / Sell Ticket** | Tapping a stock in Markets, Watchlist, or Portfolio opens its Stock Detail view (`OrderTicketScreen`) with TradingView chart, indicators, OHLC/Market Depth, and **Buy / Sell** actions leading to `PlaceOrderScreen`. Displays live LTP & projected order value, 3-Month Zero Brokerage & statutory charges breakdown, inline quantity/balance/held-qty validation, instant-LTP execution, and `OrderConfirmationScreen`. |
| **Watchlist** | Create, rename, and delete multiple watchlists (`WatchlistController`). Add/remove stocks via the 10-stock `StockPickerSheet`, drag-to-reorder rows with stable symbol keys, swipe-to-remove with undo, mini index strip, and empty states. Persisted across restarts. |
| **MFs** | Mutual Funds section (`MutualFundsScreen` & `MutualFundDetailScreen`) with holdings dashboard, fund exploration, and SIP management. |
| **Alerts, Account & Security** | Price-change and order notifications (`NotificationsScreen` + `flutter_local_notifications` with deep links), Dark / OLED Black / Light themes (`AppPalette`), User Profile editor, 4-digit PIN + biometric unlock (`local_auth`) with Forgot PIN flow, Privacy Policy, and Help & Support with 24×7 Customer Care Helpline. |

## Architecture

```text
lib/
  main.dart                 Loads SharedPreferences, creates AppServices, starts TradingApp
  app/                      AppScope & AppServices, theme/palettes, HomeShell, animated nav icons, splash screen
  core/
    money/                  Money (integer paise), Percent, Indian digit grouping formatter
    persistence/            JsonStore (SharedPreferences wrapper with corruption recovery)
    widgets/                PriceFlash, sparklines, TradingView WebView chart, interactive chart, logos, haptics
  market/                   Instruments (10 NSE stocks), IndexSpec, Quote, MarketFeed, MockMarketFeed, PriceStore, history
    ui/                     MarketsScreen, FeedSettingsSheet, IndexDetailScreen
  features/
    watchlist/              Watchlist model, repository, controller, StockPickerSheet, WatchlistRow, WatchlistScreen
    trading/                Order, Holding, OrderRules, TradeCharges, WalletTransaction, PortfolioController/Repository
      ui/                   OrderTicketScreen, PlaceOrderScreen, OrderConfirmationScreen, OrderHistoryScreen, WalletTopUpSheet
    holdings/               HoldingsViewModel (live sorting + totals), HoldingRow, HoldingsScreen
    mutual_funds/           MutualFund model, MutualFundController, MutualFundsScreen, MutualFundDetailScreen
    notifications/          NotificationItem, PriceAlertService, NotificationsScreen
    settings/               SettingsController, SettingsScreen (Customer Care Helpline + tickets), PinLockScreen
test/
  core/                     Money & INR formatting unit tests
  features/                 Watchlist controller, trading/order rules, and holdings view-model unit tests
  market/                   MockMarketFeed & PriceStore resilience tests
  helpers/                  FakeMarketFeed for deterministic widget tests
  widget_test.dart          End-to-end widget tests for Watchlist, Markets, Ticket, Holdings, MFs, Alerts, Settings & PIN
```

### Dependencies

From `pubspec.yaml`:

- `shared_preferences` — local JSON persistence for watchlists, wallet/holdings/orders, mutual funds, settings, and notifications
- `lucide_icons_flutter` — consistent vector iconography across screens
- `cached_network_image` — cached company logo rendering
- `webview_flutter` — interactive TradingView Lightweight Charts rendering
- `flutter_local_notifications` — local price/order notifications with payload navigation
- `local_auth` — biometric unlock support alongside 4-digit app PIN

### Data Flow & Performance

```text
MockMarketFeed ──batched ticks──▶ PriceStore ──ValueNotifier<Quote> per symbol──▶ Row Widgets
 (60 Hz heartbeat)             (single source)                                 (RepaintBoundary)
```

- **Single source of truth:** `PriceStore` maintains one `ValueNotifier<Quote>` per symbol for the entire app (`Markets`, `Watchlist`, `Portfolio`, `PlaceOrderScreen`, `PriceAlertService`).
- **Targeted rebuilds:** Ticking a symbol rebuilds only widgets listening to that symbol inside isolated `RepaintBoundary` layers, avoiding full-list rebuilds even at 50–200 ticks/sec.
- **Correct rebinds:** `WatchlistRow` keys rows by watchlist and symbol and resets `PriceFlash` cleanly in `didUpdateWidget` after drags or removals.
- **Exact money math:** `Money` stores integer paise without `double` arithmetic in balances, average cost, or P&L calculations. `PortfolioController.placeOrder` re-reads live `PriceStore` LTP and re-validates balance/holdings at submission time before committing atomically via `JsonStore`.

## Expected Scenario Coverage

| Scenario | Implementation & Tests |
|---|---|
| Watchlists & stocks persist across restarts | `WatchlistRepository` (`JsonStore`); `test/features/watchlist_controller_test.dart` |
| Reorder keeps live price binding accurate | Symbol-keyed rows + `PriceFlash.didUpdateWidget`; `watchlist_controller_test.dart` |
| Removed stock stops receiving ticks & stays deleted | Listener disposal on unmount + immediate persistence |
| Same stock across two watchlists shares identical live prices | Shared `ValueNotifier<Quote>` per symbol; `test/market/market_test.dart` |
| Empty watchlist & empty holdings states | `EmptyState` across Watchlist & Holdings; `test/widget_test.dart` |
| Row tap pre-fills stock for Buy/Sell | `Markets`, `Watchlist`, and `Holdings` rows navigate with selected symbol |
| Stress tick rate (50–200 ticks/sec) stays responsive | Single 60 Hz batched heartbeat in `MockMarketFeed`; `FeedSettingsSheet` |
| Up vs down tick flash colors | `PriceFlash` (green up / red down fade); `test/widget_test.dart` |
| Live ticket updates, balance/qty/fractional guards & decimal precision | `OrderRules`, `Money`, `PlaceOrderScreen`; `test/core/money_test.dart`, `test/features/trading_test.dart` |
| Live P&L sorting & aggregate total accuracy | `HoldingsViewModel`; `test/features/holdings_test.dart`, `test/widget_test.dart` |
