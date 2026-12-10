import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trading_app/core/money/money.dart';
import 'package:trading_app/core/persistence/json_store.dart';
import 'package:trading_app/features/trading/order.dart';
import 'package:trading_app/features/trading/order_rules.dart';
import 'package:trading_app/features/trading/portfolio_controller.dart';
import 'package:trading_app/features/trading/portfolio_repository.dart';
import 'package:trading_app/features/trading/trade_charges.dart';
import 'package:trading_app/features/trading/wallet_transaction.dart';
import 'package:trading_app/market/price_store.dart';

import '../helpers/fake_market_feed.dart';

void main() {
  group('OrderRules.parseQuantity', () {
    String? errorFor(String input) => OrderRules.parseQuantity(input).error;

    test('accepts positive whole numbers', () {
      expect(OrderRules.parseQuantity('10').quantity, 10);
      expect(OrderRules.parseQuantity(' 007 ').quantity, 7);
      expect(OrderRules.parseQuantity('100000').quantity, 100000);
    });

    test('rejects empty, zero, negative, fractional and junk input', () {
      expect(errorFor(''), 'Enter a quantity');
      expect(errorFor('0'), contains('at least 1'));
      expect(errorFor('000'), contains('at least 1'));
      expect(errorFor('-5'), contains('greater than zero'));
      expect(errorFor('1.5'), contains('whole shares'));
      expect(errorFor('2.0'), contains('whole shares'));
      expect(errorFor('1-2'), contains('valid whole number'));
      expect(errorFor('100001'), contains('Maximum'));
      expect(errorFor('99999999999999999999'), contains('Maximum'));
    });
  });

  group('PortfolioController', () {
    late FakeMarketFeed feed;
    late PriceStore prices;
    late JsonStore store;
    late PortfolioController portfolio;

    PortfolioController newController(JsonStore s) => PortfolioController(
          repository: PortfolioRepository(s),
          prices: prices,
          clock: () => DateTime(2026, 12, 8, 10),
        )..load();

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = JsonStore(await SharedPreferences.getInstance());
      feed = FakeMarketFeed();
      prices = PriceStore(feed: feed);
      portfolio = newController(store);
    });

    tearDown(() {
      prices.dispose();
      feed.dispose();
    });

    Order fill(OrderSide side, String symbol, int qty) {
      final result =
          portfolio.placeOrder(symbol: symbol, side: side, quantity: qty);
      expect(result, isA<OrderFilled>(), reason: '$result');
      return (result as OrderFilled).order;
    }

    test('buy executes at LTP at submission and debits exactly', () {
      feed.tick('INFY', '1580.15');
      final order = fill(OrderSide.buy, 'INFY', 3);

      expect(order.price, Money.parse('1580.15'));
      expect(order.value, Money.parse('4740.45'));
      expect(portfolio.balance, Money.parse('995259.55'));
      expect(portfolio.holdingOf('INFY')!.quantity, 3);
      expect(portfolio.holdingOf('INFY')!.averagePrice, Money.parse('1580.15'));
    });

    test('price moving after the ticket was opened uses the new LTP', () {
      feed.tick('TCS', '3400.00');
      // ...user is looking at ₹3400, then a tick arrives before submit:
      feed.tick('TCS', '3401.05');
      final order = fill(OrderSide.buy, 'TCS', 1);
      expect(order.price, Money.parse('3401.05'));
    });

    test('repeated buys update the average price without drift', () {
      feed.tick('ITC', '410.10');
      fill(OrderSide.buy, 'ITC', 1);
      feed.tick('ITC', '410.20');
      fill(OrderSide.buy, 'ITC', 2);

      final holding = portfolio.holdingOf('ITC')!;
      expect(holding.quantity, 3);
      expect(holding.invested, Money.parse('1230.50'));
      // 1230.50 / 3 = 410.1666… → ₹410.17
      expect(holding.averagePrice, Money.parse('410.17'));
      expect(
        portfolio.balance + holding.invested,
        PortfolioController.initialBalance,
      );
    });

    test('blocks buys larger than the available balance', () {
      feed.tick('LT', '3655.10');
      final result = portfolio.placeOrder(
        symbol: 'LT',
        side: OrderSide.buy,
        quantity: 274, // 274 × 3655.10 = 10,01,497.40 > 10,00,000
      );
      expect(result, isA<OrderRejected>());
      expect((result as OrderRejected).reason, contains('Insufficient'));
      expect(portfolio.balance, PortfolioController.initialBalance);
      expect(portfolio.orders, isEmpty);
    });

    test('blocks selling more than held, and selling unheld stock', () {
      feed.tick('SBIN', '812.45');
      fill(OrderSide.buy, 'SBIN', 5);

      final tooMany =
          portfolio.placeOrder(symbol: 'SBIN', side: OrderSide.sell, quantity: 6);
      expect(tooMany, isA<OrderRejected>());

      final notHeld =
          portfolio.placeOrder(symbol: 'TCS', side: OrderSide.sell, quantity: 1);
      expect(notHeld, isA<OrderRejected>());
      expect(portfolio.heldQuantity('SBIN'), 5);
    });

    test('partial sell keeps average cost; full sell removes holding', () {
      feed.tick('AXISBANK', '1000.00');
      fill(OrderSide.buy, 'AXISBANK', 3);
      feed.tick('AXISBANK', '1010.00');
      fill(OrderSide.buy, 'AXISBANK', 1); // invested ₹4010.00 for 4 shares

      feed.tick('AXISBANK', '1100.00');
      final partial = fill(OrderSide.sell, 'AXISBANK', 1);
      // Cost of 1 share = 4010/4 = 1002.50 → realised 97.50
      expect(partial.realizedPnl, Money.parse('97.50'));
      final h = portfolio.holdingOf('AXISBANK')!;
      expect(h.quantity, 3);
      expect(h.invested, Money.parse('3007.50'));
      expect(h.averagePrice, Money.parse('1002.50'));

      fill(OrderSide.sell, 'AXISBANK', 3);
      expect(portfolio.holdingOf('AXISBANK'), isNull);
      // Net: bought 4010.00, sold 1100 × 4 = 4400.00 → +390.00
      expect(
        portfolio.balance,
        PortfolioController.initialBalance + Money.parse('390.00'),
      );
    });

    test('wallet, holdings and orders persist across restarts', () async {
      feed.tick('HDFCBANK', '1725.65');
      fill(OrderSide.buy, 'HDFCBANK', 10);
      fill(OrderSide.sell, 'HDFCBANK', 4);
      await store.flush();

      final restored = newController(store);
      expect(restored.balance, portfolio.balance);
      expect(restored.heldQuantity('HDFCBANK'), 6);
      expect(restored.holdingOf('HDFCBANK')!.invested,
          portfolio.holdingOf('HDFCBANK')!.invested);
      expect(restored.orders.map((o) => o.side),
          [OrderSide.sell, OrderSide.buy]);
    });

    test('corrupt stored portfolio falls back to a fresh wallet', () async {
      SharedPreferences.setMockInitialValues(
        {PortfolioRepository.storageKey: '{"balancePaise":"lots"}'},
      );
      final fresh = newController(JsonStore(await SharedPreferences.getInstance()));
      expect(fresh.balance, PortfolioController.initialBalance);
      expect(fresh.holdings, isEmpty);
    });

    test('wallet top-up updates balance, records ledger tx and persists', () async {
      expect(
        portfolio.topUp(amount: Money.zero),
        isNotNull,
      );
      expect(
        portfolio.topUp(
          amount: const Money.rupees(50000),
          method: 'UPI • Instant',
        ),
        isNull,
      );
      expect(
        portfolio.balance,
        PortfolioController.initialBalance + const Money.rupees(50000),
      );
      expect(portfolio.transactions, hasLength(1));
      expect(portfolio.transactions.first.type, WalletTransactionType.deposit);

      feed.tick('TCS', '3400.00');
      fill(OrderSide.buy, 'TCS', 2);
      expect(portfolio.ordersFor('TCS'), hasLength(1));
      expect(portfolio.transactions, hasLength(2));
      await store.flush();

      final restored = newController(store);
      expect(restored.balance, portfolio.balance);
      expect(restored.transactions, hasLength(2));
      expect(restored.transactions.last.type, WalletTransactionType.deposit);
    });

    test('computes NSE delivery charges accurately with 3-month zero brokerage',
        () {
      const tradeValue = Money.rupees(100000); // ₹1,00,000
      final buyZero = TradeCharges.compute(
        side: OrderSide.buy,
        tradeValue: tradeValue,
        zeroBrokerage: true,
      );
      // Standard brokerage: min(0.03% of 1,00,000 = ₹30, ₹20) = ₹20.00
      expect(buyZero.standardBrokerage, const Money.rupees(20));
      expect(buyZero.brokerage, Money.zero);
      expect(buyZero.brokerageSaved, const Money.rupees(20));
      expect(buyZero.stt, const Money.rupees(100)); // 0.1%
      expect(buyZero.nseCharges, Money.parse('2.97')); // 0.00297%
      expect(buyZero.stampDuty, const Money.rupees(15)); // 0.015% buy only
      expect(buyZero.sebiCharges, Money.parse('0.10')); // 0.0001%
      expect(buyZero.ipftCharges, Money.parse('0.10')); // 0.0001%

      final sellStd = TradeCharges.compute(
        side: OrderSide.sell,
        tradeValue: const Money.rupees(10000),
        zeroBrokerage: false,
      );
      expect(sellStd.brokerage, Money.parse('3.00')); // 0.03% < ₹20
      expect(sellStd.brokerageSaved, Money.zero);
      expect(sellStd.stampDuty, Money.zero); // Buy only
    });
  });
}
