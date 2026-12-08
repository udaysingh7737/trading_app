import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/app/app.dart';
import 'package:trading_app/app/app_services.dart';

import 'helpers/fake_market_feed.dart';

/// End-to-end flows through the real UI, driven by a deterministic feed.
void main() {
  late FakeMarketFeed feed;

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    feed = FakeMarketFeed();
    final services = AppServices.create(prefs, feed: feed, startFeed: false);
    await tester.pumpWidget(TradingApp(services: services));
    await tester.pumpAndSettle();
  }

  Future<void> openTicket(WidgetTester tester, String symbol) async {
    await tester.tap(find.text(symbol).first);
    await tester.pumpAndSettle();
  }

  testWidgets('watchlist shows seeded stocks and live prices', (tester) async {
    await pumpApp(tester);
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
    expect(find.text('Holdings'), findsWidgets);
    expect(find.text('2 shares'), findsOneWidget);

    feed.tick('RELIANCE', '1290.40');
    await tester.pump();
    // Row P&L and the aggregate summary agree: 2 × ₹5.00.
    expect(find.text('+₹10.00'), findsNWidgets(2));
    await tester.pumpAndSettle();
  });

  testWidgets('empty holdings shows an empty state', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Holdings'));
    await tester.pumpAndSettle();
    expect(find.text('No holdings yet'), findsOneWidget);
  });
}
