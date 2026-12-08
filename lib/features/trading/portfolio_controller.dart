import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import '../../market/price_store.dart';
import 'holding.dart';
import 'order.dart';
import 'order_rules.dart';
import 'portfolio_repository.dart';

sealed class OrderResult {
  const OrderResult();
}

final class OrderFilled extends OrderResult {
  const OrderFilled(this.order);
  final Order order;
}

final class OrderRejected extends OrderResult {
  const OrderRejected(this.reason);
  final String reason;
}

/// Wallet + holdings + order history, and the (simulated) order execution.
class PortfolioController extends ChangeNotifier {
  PortfolioController({
    required PortfolioRepository repository,
    required PriceStore prices,
    DateTime Function()? clock,
  })  : _repository = repository,
        _prices = prices,
        _clock = clock ?? DateTime.now;

  /// Starting virtual cash: ₹10,00,000.
  static const Money initialBalance = Money.rupees(1000000);

  final PortfolioRepository _repository;
  final PriceStore _prices;
  final DateTime Function() _clock;

  Money _balance = initialBalance;
  Map<String, Holding> _holdings = const {};
  List<Order> _orders = const [];
  int _orderSequence = 0;

  Money get balance => _balance;

  /// Current positions keyed by symbol (unmodifiable).
  Map<String, Holding> get holdings => _holdings;

  /// Newest first (unmodifiable).
  List<Order> get orders => _orders;

  Holding? holdingOf(String symbol) => _holdings[symbol];

  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  void load() {
    final snapshot = _repository.load();
    if (snapshot == null) return;
    _balance = snapshot.balance.isNegative ? Money.zero : snapshot.balance;
    _holdings = Map.unmodifiable({
      for (final h in snapshot.holdings)
        if (_prices.isKnown(h.symbol)) h.symbol: h,
    });
    _orders = List.unmodifiable(snapshot.orders);
    notifyListeners();
  }

  /// Executes a market order at the LTP **at this instant**.
  ///
  /// The price is read from the [PriceStore] here rather than taken from the
  /// UI, so the fill can never use a stale price the ticket showed a frame
  /// ago. All checks are repeated against that price.
  OrderResult placeOrder({
    required String symbol,
    required OrderSide side,
    required int quantity,
  }) {
    if (!_prices.isKnown(symbol)) {
      return OrderRejected('Unknown instrument $symbol');
    }
    final price = _prices.quoteOf(symbol).ltp;
    final error = OrderRules.check(
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      availableBalance: _balance,
      heldQuantity: heldQuantity(symbol),
    );
    if (error != null) return OrderRejected(error);

    final value = price * quantity;
    final holdings = Map<String, Holding>.of(_holdings);
    Money? realizedPnl;

    switch (side) {
      case OrderSide.buy:
        _balance -= value;
        final existing = holdings[symbol];
        holdings[symbol] = existing == null
            ? Holding(symbol: symbol, quantity: quantity, invested: value)
            : existing.buy(quantity, price);
      case OrderSide.sell:
        final existing = holdings[symbol]!;
        final releasedCost = existing.costOf(quantity);
        realizedPnl = value - releasedCost;
        _balance += value;
        final remaining = existing.quantity - quantity;
        if (remaining == 0) {
          holdings.remove(symbol);
        } else {
          holdings[symbol] = Holding(
            symbol: symbol,
            quantity: remaining,
            invested: existing.invested - releasedCost,
          );
        }
    }

    final now = _clock();
    final order = Order(
      id: _nextOrderId(now),
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      executedAt: now,
      balanceAfter: _balance,
      realizedPnl: realizedPnl,
    );
    _holdings = Map.unmodifiable(holdings);
    _orders = List.unmodifiable([order, ..._orders]);
    _commit();
    return OrderFilled(order);
  }

  /// Debug helper: restore starting cash and clear holdings/history.
  void reset() {
    _balance = initialBalance;
    _holdings = const {};
    _orders = const [];
    _commit();
  }

  String _nextOrderId(DateTime now) {
    _orderSequence = (_orderSequence + 1) % 1000;
    return 'ORD${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}'
        '${_orderSequence.toString().padLeft(3, '0')}';
  }

  void _commit() {
    notifyListeners();
    unawaited(_repository.save(PortfolioSnapshot(
      balance: _balance,
      holdings: _holdings.values.toList(),
      orders: _orders,
    )));
  }
}
