import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/app/app.dart';
import 'package:trading_app/app/app_services.dart';

import 'helpers/fake_market_feed.dart';

/// End-to-end flows through the real UI, driven by a deterministic feed.
void main() {
  late FakeMarketFeed feed;

  Future<AppServices> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    feed = FakeMarketFeed();
    final services = AppServices.create(prefs, feed: feed, startFeed: false);
    await tester.pumpWidget(TradingApp(services: services));
    await tester.pumpAndSettle();
    return services;
  }

  Future<void> openTicket(WidgetTester tester, String symbol) async {
    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(symbol).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('BUY'));
    await tester.pumpAndSettle();
  }

  testWidgets('watchlist shows seeded stocks and live prices', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Watchlist'));
    await tester.pumpAndSettle();
    expect(find.text('My Watchlist · 5'), findsOneWidget);
    expect(find.text('RELIANCE'), findsOneWidget);
    expect(find.text('₹1,285.40'), findsOneWidget);

    feed.tick('RELIANCE', '1290.00');
    await tester.pump();
    expect(find.text('₹1,290.00'), findsOneWidget);
    await tester.pumpAndSettle(); // let the flash finish
  });

  testWidgets('ticket validates quantity inline', (tester) async {
    await pumpApp(tester);
    await openTicket(tester, 'TCS');

    final field = find.byType(TextField);
    for (final (input, message) in [
      ('1.5', 'Only whole shares can be traded (no fractions)'),
      ('-3', 'Quantity must be greater than zero'),
      ('0', 'Quantity must be at least 1'),
    ]) {
      await tester.enterText(field, input);
      await tester.pump();
      expect(find.text(message), findsOneWidget, reason: input);
      final button = tester.widget<FilledButton>(find.byType(FilledButton));
      expect(button.onPressed, isNull, reason: 'submit must be disabled');
    }

    // ₹3,412.75 × 300 = ₹10,23,825.00 > ₹10,00,000
    await tester.enterText(field, '300');
    await tester.pump();
    expect(find.textContaining('Insufficient balance'), findsOneWidget);
  });

  testWidgets('ticket LTP and order value update live', (tester) async {
    await pumpApp(tester);
    await openTicket(tester, 'INFY');
    await tester.enterText(find.byType(TextField), '10');
    await tester.pump();
    expect(find.text('₹15,802.00'), findsOneWidget); // 10 × 1580.20

    feed.tick('INFY', '1581.35');
    await tester.pump();
    expect(find.text('₹15,813.50'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('buy → confirmation → holdings with live P&L', (tester) async {
    await pumpApp(tester);
    await openTicket(tester, 'RELIANCE');
    await tester.enterText(find.byType(TextField), '2');
    await tester.pump();

    await tester.tap(find.text('BUY 2 × RELIANCE'));
    await tester.pumpAndSettle();
    expect(find.text('Buy order executed'), findsOneWidget);
    expect(find.text('₹2,570.80'), findsOneWidget); // 2 × 1285.40

    await tester.tap(find.text('View holdings'));
    await tester.pumpAndSettle();
    expect(find.text('Portfolio'), findsWidgets);
    expect(find.text('2 shares'), findsOneWidget);

    feed.tick('RELIANCE', '1290.40');
    await tester.pump();
    // Row P&L and the aggregate summary agree: 2 × ₹5.00.
    expect(find.text('+₹10.00'), findsNWidgets(2));
    await tester.pumpAndSettle();
  });

  testWidgets('empty holdings shows an empty state', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Portfolio'));
    await tester.pumpAndSettle();
    expect(find.text('No holdings yet'), findsOneWidget);
  });

  testWidgets('markets screen shows indices, live ticks, search and sort',
      (tester) async {
    await pumpApp(tester);

    expect(find.text('SENSEX'), findsOneWidget);
    expect(find.text('NIFTY 50'), findsOneWidget);
    expect(find.text('BANK NIFTY'), findsOneWidget);
    expect(find.text('All Stocks (10)'), findsOneWidget);
    expect(find.text('1,285.40'), findsOneWidget);

    feed.tick('RELIANCE', '1295.00');
    await tester.pump();
    expect(find.text('1,295.00'), findsOneWidget);

    await tester.tap(find.byTooltip('Search stocks'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'INFY');
    await tester.pumpAndSettle();
    expect(find.text('Results (1)'), findsOneWidget);
    expect(find.byKey(const ValueKey('INFY')), findsOneWidget);
    expect(find.byKey(const ValueKey('RELIANCE')), findsNothing);
    await tester.pumpAndSettle();
  });

  testWidgets('splash screen animates and transitions to home', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    feed = FakeMarketFeed();
    final services = AppServices.create(prefs, feed: feed, startFeed: false);

    await tester.pumpWidget(TradingApp(services: services, showSplash: true));
    expect(find.text('021 Trade'), findsOneWidget);
    expect(find.text('LIVE NSE EQUITIES'), findsOneWidget);

    await tester.pumpAndSettle();
    expect(find.text('LIVE NSE EQUITIES'), findsNothing);
    expect(find.text('SENSEX'), findsOneWidget);
  });

  testWidgets('wallet top up, transaction details and per-stock orders work',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('Portfolio'));
    await tester.pumpAndSettle();

    // Top up wallet from Portfolio summary
    await tester.tap(find.text('+ Top up'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+₹50,000'));
    await tester.pump();
    await tester.tap(find.text('Add ₹50,000.00 to Wallet'));
    await tester.pumpAndSettle();
    expect(find.text('₹10,50,000.00'), findsOneWidget);

    // Open Order history -> tap deposit row -> see TransactionDetailSheet
    await tester.tap(find.byTooltip('Order history'));
    await tester.pumpAndSettle();
    expect(find.text('Wallet Deposit'), findsOneWidget);
    await tester.tap(find.text('Wallet Deposit'));
    await tester.pumpAndSettle();
    expect(find.text('Balance before'), findsOneWidget);
    expect(find.text('Balance after'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Buy RELIANCE -> open RELIANCE ticket again -> see Your position & Your orders
    await openTicket(tester, 'RELIANCE');
    await tester.tap(find.text('BUY 1 × RELIANCE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View holdings'));
    await tester.pumpAndSettle();

    // Open Order history -> verify buy order receipt includes charge breakdown
    await tester.tap(find.byTooltip('Order history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('RELIANCE').first);
    await tester.pumpAndSettle();
    expect(find.text('Brokerage & charges'), findsOneWidget);
    expect(find.text('0% BROKERAGE'), findsOneWidget);
    await tester.ensureVisible(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('RELIANCE')));
    await tester.pumpAndSettle();
    final ticketScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Your position'),
      300,
      scrollable: ticketScroll,
    );
    expect(find.text('Your position'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Your orders (RELIANCE)'),
      300,
      scrollable: ticketScroll,
    );
    expect(find.text('Your orders (RELIANCE)'), findsOneWidget);
  });

  testWidgets('alerts tab and settings (theme, profile, support) work',
      (tester) async {
    await pumpApp(tester);

    // Notifications via AppBar bell button
    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();
    expect(find.text('No price alerts yet'), findsOneWidget);
    await tester.tap(find.text('Send sample alert'));
    await tester.pumpAndSettle();
    expect(find.text('No price alerts yet'), findsNothing);

    // Settings screen from notifications AppBar
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Account & Settings'), findsOneWidget);

    // Theme switch
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    // Privacy policy
    await tester.scrollUntilVisible(find.text('Privacy Policy'), 200);
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.text('1. Local-first simulated trading'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Support form & Customer Care Helpline
    await tester.tap(find.text('Help & Support'));
    await tester.pumpAndSettle();
    expect(find.text('Customer Care & Helpline'), findsOneWidget);
    expect(find.text('1800-021-8723'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Submit request'), 200);
    await tester.enterText(
      find.widgetWithText(TextField, 'Subject'),
      'Wallet question',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Details'),
      'Checking simulated top-up limits for testing.',
    );
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('RECENT REQUESTS'), findsOneWidget);
  });

  testWidgets('4-digit PIN lock setup, lock, unlock and forgot PIN work',
      (tester) async {
    await pumpApp(tester);

    // Open Settings via user avatar menu on Markets screen
    await tester.tap(find.byTooltip('Account & Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('4-digit App PIN Lock'), 300);
    await tester.tap(find.text('4-digit App PIN Lock'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '2580');
    await tester.pump();
    await tester.tap(find.text('Save PIN'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Lock app now'), 200);
    await tester.tap(find.text('Lock app now'));
    await tester.pumpAndSettle();

    expect(find.text('Unlock 021 Trade'), findsOneWidget);
    expect(find.text('Use Fingerprint / Biometrics'), findsOneWidget);
    for (final d in ['2', '5', '8', '0']) {
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Unlock 021 Trade'), findsNothing);
    expect(find.textContaining('All Stocks'), findsOneWidget);

    // Lock again from Markets avatar menu and verify Forgot PIN? dummy OTP flow
    await tester.tap(find.byTooltip('Account & Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lock App'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock 021 Trade'), findsOneWidget);

    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send OTP'));
    await tester.pumpAndSettle();
    expect(find.textContaining('482910'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, '6-digit OTP'),
      '482910',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'New 4-digit PIN'),
      '1357',
    );
    await tester.tap(find.text('Verify & Reset PIN'));
    await tester.pumpAndSettle();
    expect(find.text('Unlock 021 Trade'), findsNothing);
    expect(find.textContaining('All Stocks'), findsOneWidget);
  });

  testWidgets('tapping an index opens read-only IndexDetailScreen with chart',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('NIFTY 50'));
    await tester.pumpAndSettle();

    expect(find.text('NSE · Benchmark Index'), findsOneWidget);
    expect(find.text('Constituent Stocks (8)'), findsOneWidget);
    expect(find.text('Buy'), findsNothing);
    expect(find.text('Sell'), findsNothing);
  });

  testWidgets('notification payload navigates to stock page or wallet',
      (tester) async {
    final services = await pumpApp(tester);

    services.alerts.pendingRoutePayload.value = 'stock:RELIANCE';
    await tester.pumpAndSettle();
    expect(find.text('NSE · RELIANCE'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    services.alerts.pendingRoutePayload.value = 'wallet';
    await tester.pumpAndSettle();
    expect(find.text('Transactions & orders'), findsOneWidget);
  });

  testWidgets('fullscreen chart exposes industry-standard indicators & controls',
      (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('RELIANCE').first);
    await tester.pumpAndSettle();

    // Expand to FullscreenChartScreen from Stock Detail
    await tester.tap(find.byTooltip('Indicators (SMA, EMA, BB, VWAP, VOL)').evaluate().isNotEmpty
        ? find.byTooltip('Indicators (SMA, EMA, BB, VWAP, VOL)')
        : find.byWidgetPredicate(
            (w) => w is InkWell && w.borderRadius == BorderRadius.circular(10),
          ).last);
    await tester.pumpAndSettle();

    expect(find.text('SMA9'), findsOneWidget);
    expect(find.text('EMA20'), findsOneWidget);
    expect(find.text('BB'), findsOneWidget);
    expect(find.text('VWAP'), findsOneWidget);
    expect(find.text('LOG'), findsOneWidget);
    expect(find.text('GRID'), findsOneWidget);

    // Open Indicators bottom sheet
    await tester.tap(find.byTooltip('Indicators (SMA, EMA, BB, VWAP, VOL)'));
    await tester.pumpAndSettle();
    expect(find.text('Technical Indicators & Overlays'), findsOneWidget);
    expect(find.text('Bollinger Bands (20, 2)'), findsOneWidget);
  });

  testWidgets('mutual funds dashboard shows holdings, explore, SIPs and invest',
      (tester) async {
    await pumpApp(tester);

    await tester.tap(find.text('MFs'));
    await tester.pumpAndSettle();

    expect(find.text('Mutual Funds'), findsOneWidget);
    expect(find.text('Mutual Fund Value'), findsOneWidget);
    expect(find.text('Your Fund Holdings (2)'), findsOneWidget);
    expect(find.text('Category Allocation'), findsOneWidget);
    expect(find.text('Parag Parikh Flexi Cap Direct Growth'), findsOneWidget);

    // Explore & invest via Monthly SIP
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nippon India Small Cap Direct Growth'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start SIP'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('₹1000'));
    await tester.pump();
    await tester.tap(find.text('Confirm Monthly SIP'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Dashboard (3)'), findsOneWidget);
    expect(find.text('SIPs (2)'), findsOneWidget);
  });
}
