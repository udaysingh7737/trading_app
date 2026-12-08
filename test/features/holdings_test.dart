import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/core/persistence/json_store.dart';
import 'package:trading_app/features/holdings/holdings_view_model.dart';
import 'package:trading_app/features/trading/order.dart';
import 'package:trading_app/features/trading/portfolio_controller.dart';
import 'package:trading_app/features/trading/portfolio_repository.dart';
import 'package:trading_app/market/price_store.dart';

import '../helpers/fake_market_feed.dart';

void main() {
  late FakeMarketFeed feed;
  late PriceStore prices;
  late PortfolioController portfolio;
  late HoldingsViewModel vm;

  void buy(String symbol, String price, int qty) {
    feed.tick(symbol, price);
    final r = portfolio.placeOrder(symbol: symbol, side: OrderSide.buy, quantity: qty);
    expect(r, isA<OrderFilled>());
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    feed = FakeMarketFeed();
    prices = PriceStore(feed: feed);
    portfolio = PortfolioController(
      repository: PortfolioRepository(JsonStore(await SharedPreferences.getInstance())),
      prices: prices,
    );
    // Buy at the price, then move prices to create P&L.
    buy('TCS', '3400.00', 2); // later 3410 → +20
    buy('ITC', '400.00', 10); // later 399 → -10
    buy('SBIN', '800.00', 5); // later 801 → +5
    feed.tick('TCS', '3410.00');
    feed.tick('ITC', '399.00');
    feed.tick('SBIN', '801.00');
    vm = HoldingsViewModel(portfolio: portfolio, prices: prices);
  });

  tearDown(() {
    vm.dispose();
    prices.dispose();
    feed.dispose();
  });

  test('defaults to P&L descending', () {
    expect(vm.field, HoldingsSortField.pnl);
    expect(vm.order, ['TCS', 'SBIN', 'ITC']);
  });

  test('re-sorts live when a row crosses from loss to gain', () {
    var notifications = 0;
    vm.addListener(() => notifications++);

    feed.tick('ITC', '403.00'); // ITC now +30 → top
    expect(vm.order, ['ITC', 'TCS', 'SBIN']);
    expect(notifications, 1);

    // A tick that doesn't change the order doesn't notify.
    feed.tick('ITC', '403.05');
    expect(notifications, 1);
  });

  test('sorts by value and symbol, toggling direction', () {
    vm.sortBy(HoldingsSortField.currentValue);
    expect(vm.order, ['TCS', 'SBIN', 'ITC']); // 6820, 4005, 3990
    vm.sortBy(HoldingsSortField.currentValue);
    expect(vm.order, ['ITC', 'SBIN', 'TCS']);
    vm.sortBy(HoldingsSortField.symbol);
    expect(vm.order, ['ITC', 'SBIN', 'TCS']);
    expect(vm.descending, isFalse);
  });

  test('summary always equals the sum of the rows', () {
    for (final price in ['3399.95', '3500.00', '3123.45']) {
      feed.tick('TCS', price);
      final totals = vm.totals();
      var rowsPnl = Money.zero;
      var rowsValue = Money.zero;
      for (final h in portfolio.holdings.values) {
        final ltp = prices.quoteOf(h.symbol).ltp;
        rowsPnl += h.pnl(ltp);
        rowsValue += h.currentValue(ltp);
      }
      expect(totals.pnl, rowsPnl);
      expect(totals.currentValue, rowsValue);
    }
  });

  test('selling the whole position removes the row', () {
    final r = portfolio.placeOrder(symbol: 'ITC', side: OrderSide.sell, quantity: 10);
    expect(r, isA<OrderFilled>());
    expect(vm.order, ['TCS', 'SBIN']);
  });
}
