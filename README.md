# Trading App (Flutter)

A simulated equities trading app: multiple watchlists, a live market overview
driven by a mock real-time feed, a Buy/Sell ticket, and a holdings view with
live P&L. No backend; everything runs on-device.

Stocks: `RELIANCE, TCS, INFY, HDFCBANK, ICICIBANK, SBIN, ITC, LT, BHARTIARTL, AXISBANK`

## Run

Requires Flutter **3.27+** (stable).

```bash
flutter pub get && flutter run
```

That's all. The only dependency is `shared_preferences`. You get ₹10,00,000
of virtual cash on first launch.

Tests:

```bash
flutter test
```

### Tick rate

The default is 2 ticks/sec per stock (20/sec overall). You can change it:

- **At runtime:** Markets tab → tune icon (top right) → pick 0.5–20 ticks/sec
  per stock. 20/s × 10 stocks = 200 ticks/sec, which is the stress test. The
  same sheet pauses the feed and resets the wallet.
- **At build time:** `flutter run --dart-define=TICK_RATE=10`
- **In code:** `FeedConfig` in `lib/market/mock_market_feed.dart`

The Markets header shows the configured rate and the **measured** ticks/sec
the app is actually applying.

## Features

| Tab | What it does |
|---|---|
| **Watchlist** | Create, rename and delete watchlists (chips at the top). Add stocks from a picker with live prices. Drag ≡ to reorder, swipe left to remove (with undo). Tap a row to open the ticket. Saved across restarts. |
| **Markets** | All 10 stocks: LTP, high/low, change and change %. The LTP cell flashes green on an up-tick and red on a down-tick. |
| **Ticket** | Buy/Sell toggle and quantity field. LTP, order value and balance-after update live. Errors show inline. The order fills at the LTP at the moment you submit, then a confirmation screen opens. |
| **Holdings** | Summary at the top (invested, current value, total P&L in ₹ and %, cash). Each row shows qty, avg cost, LTP, invested, value and P&L in ₹ and %. Sort by P&L (default, descending), value or symbol; tap the active sort again to flip direction. Order history is behind the receipt icon. |

## Architecture

```
lib/
  main.dart                 Loads prefs, builds AppServices, runApp
  app/                      Composition root (AppServices + AppScope), theme, shell
  core/
    money/                  Money (integer paise), Percent, INR formatting
    persistence/            JsonStore (shared_preferences wrapper)
    widgets/                PriceFlash, ChangeText, EmptyState, …
  market/                   Instruments, Quote, MarketFeed, MockMarketFeed, PriceStore
    ui/                     Markets screen, feed debug sheet
  features/
    watchlist/              Model, repository, controller, ui/
    trading/                Order, Holding, OrderRules, PortfolioController, ui/ (ticket, confirmation, history)
    holdings/               HoldingsViewModel (sorting + totals), ui/
test/                       Unit tests for each layer, plus widget/E2E flows
```

State management is plain Flutter: `ChangeNotifier`/`ValueNotifier` with
`ListenableBuilder`/`ValueListenableBuilder`, and an `InheritedWidget`
(`AppScope`) for dependency injection. With no framework in the way, it's
easy to see exactly what rebuilds on each tick. The domain layers (money,
feed, rules, controllers) are UI-free and unit-tested.

### Data flow for prices

```
MockMarketFeed ──batches of ticks──▶ PriceStore ──ValueNotifier<Quote> per symbol──▶ rows
  (one 60 Hz heartbeat)               (single source of truth)        (each row watches one symbol)
```

- **Single source.** `PriceStore` is the only place prices live. Watchlists,
  Markets, the ticket, holdings and order execution all read from it.
- **Targeted rebuilds.** There is one `ValueNotifier<Quote>` per symbol. A TCS
  tick rebuilds only TCS widgets. Screens rebuild only on structural changes.
  Each row sits behind a `RepaintBoundary`, so a flash repaints that row only.
- **Under load.** The feed runs one heartbeat timer whatever the rate. Each
  beat emits the ticks that are due as one batch, so 200 ticks/sec costs about
  the same as 20. Several ticks for a symbol within one frame mark its widget
  dirty more than once, but Flutter still rebuilds it only once. After a stall
  (debugger, background), the feed caps the catch-up burst. Text uses tabular
  figures so columns don't jitter.
- **Correct bindings.** Rows find their notifier by symbol and are keyed by
  `watchlistId/symbol`. After a reorder, the row widget moves with its data,
  so it never shows another stock's ticks. A removed row disposes its
  listeners. Two watchlists holding the same stock share one notifier, so
  their prices always match.
- **Never stale.** The store keeps updating while a screen is off-screen, so
  coming back to a tab shows current prices. Tabs aren't kept alive in an
  `IndexedStack`, so hidden tabs don't do any work. The feed pauses while the
  app is in the background.
- **Robust.** The store drops malformed ticks (unknown symbol, non-positive
  price) and contains feed errors, so the price pipeline keeps running.

### Mock feed realism

Prices follow a Gaussian random walk scaled by `1/√rate`, so volatility per
second stays the same at any tick rate. A mild pull back towards the previous
close stops prices drifting too far. Every price is rounded to the NSE tick
size (₹0.05) and clamped to a ±10% circuit band. Each tick goes to a randomly
chosen stock, so arrivals are irregular like a real tape.

### Money and decimals

- `Money` stores **integer paise**. It never uses `double`, so
  `₹0.10 + ₹0.20 == ₹0.30` and `qty × LTP` is exact. Amounts are parsed from
  strings without doubles too.
- A `Holding` stores **total invested**, not an average price. The average is
  derived (`invested ÷ qty`, rounded half away from zero) only for display, so
  repeated buys can't build up rounding drift.
- A sell releases cost by the average-cost method (`invested × sold ÷ qty`,
  multiplied before dividing). Selling the whole position releases exactly
  `invested`. Realised P&L is recorded on the order.
- Percentages are integer hundredths of a percent.
- Formatting uses Indian digit grouping (`₹12,34,567.80`) and is written by
  hand, so the output doesn't depend on locale.
- The simulator uses doubles to *generate* moves, but every price it emits is
  whole paise.

### Orders and validation

- `OrderRules` is pure Dart, so it's easy to test. It rejects empty, zero,
  negative, fractional (`1.5` and `2.0`), non-numeric and oversized
  (> 1,00,000) quantities, each with its own message. The field accepts `-`
  and `.` so the app can explain why they're invalid instead of silently
  ignoring the keystroke.
- Buys are checked against the wallet balance; sells against the quantity
  held.
- On submit, `PortfolioController.placeOrder` reads the LTP from the
  `PriceStore` **at that instant** and runs every check again against that
  price. The fill price never comes from what the UI drew a frame earlier. If
  the price moved enough to fail a check, the order is rejected inline. A
  double tap can't submit twice.

### Persistence

- Each feature saves to one JSON document through `JsonStore`:
  `watchlists.v1` holds watchlists and the selected list; `portfolio.v1`
  holds wallet, holdings and orders together. Because each is a single
  document, a debited balance can't be saved without its holding.
- Writes are queued so they finish in the order they were made.
- Corrupt or unexpected data is logged and replaced with defaults instead of
  crashing. Loaded data is cleaned: unknown symbols, duplicate symbols and
  duplicate ids are dropped. The keys are versioned for future migrations.
- Order history is capped at the last 500 orders.

## How each expected scenario is covered

| Scenario | Where |
|---|---|
| Watchlists restored after restart | `WatchlistRepository`; `watchlist_controller_test` (restart simulation) |
| Reorder keeps live binding correct | Symbol-keyed rows + per-symbol notifiers; `PriceFlash.didUpdateWidget` resets on rebind |
| Removed stock stops updating, gone after restart | Row disposes listeners; persisted immediately; tested |
| Same stock in two lists shows identical prices | Same `ValueNotifier` instance; `market_test` |
| Empty watchlist / no watchlists / no holdings | `EmptyState` in each screen; widget test |
| Row tap → ticket pre-filled | Watchlist, Markets and Holdings rows |
| Only affected cells change | Per-symbol `ValueListenableBuilder` + `RepaintBoundary`; `market_test` |
| Smooth at 50+ ticks/s | Batched heartbeat, per-frame coalescing; try 20/s per stock |
| Up vs down flash colours | `PriceFlash` (green/red) |
| Prices current after navigating back | `PriceStore` lives for the app's lifetime |
| Ticket updates live | Ticket listens to quote + qty + portfolio; widget test |
| Over-balance / over-held blocked | `OrderRules.check`; unit and widget tests |
| Buy updates balance, holding, avg | `trading_test` |
| Fractional/negative/zero blocked | `OrderRules.parseQuantity`; unit and widget tests |
| No float drift | `Money`; `money_test` (1000 × ₹0.10 == ₹100) |
| Sell to zero removes holding | `trading_test`, `holdings_test` |
| P&L updates without re-rendering list | `HoldingsViewModel` notifies only when order changes; `holdings_test` |
| Sorted by P&L reorders live | `holdings_test` (loss → gain crossing) |
| Summary == sum of rows | Same quotes, same frame; `holdings_test`, widget test |

## Trade-offs and possible extensions

- No state-management package: the app is small enough that plain notifiers
  are clearer. A larger app might move to Riverpod or Bloc.
- Market orders only, with no brokerage or taxes. Limit orders, charges and
  per-order P&L reports would fit into `OrderRules` and `PortfolioController`.
- `MarketFeed` is an interface, so a WebSocket feed could replace the mock
  without changing the UI.
