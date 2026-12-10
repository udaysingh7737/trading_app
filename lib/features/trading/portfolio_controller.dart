import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import '../../market/price_store.dart';
import 'holding.dart';
import 'order.dart';
import 'order_rules.dart';
import 'portfolio_repository.dart';
import 'trade_charges.dart';
import 'wallet_transaction.dart';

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

/// Wallet + holdings + order/transaction history, and simulated execution.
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

  /// Max single wallet deposit: ₹50,00,000.
  static const Money maxTopUp = Money.rupees(5000000);

  final PortfolioRepository _repository;
  final PriceStore _prices;
  final DateTime Function() _clock;

  Money _balance = initialBalance;
  Map<String, Holding> _holdings = const {};
  List<Order> _orders = const [];
  List<WalletTransaction> _transactions = const [];
  int _sequence = 0;

  Money get balance => _balance;

  /// Current positions keyed by symbol (unmodifiable).
  Map<String, Holding> get holdings => _holdings;

  /// Newest first (unmodifiable).
  List<Order> get orders => _orders;

  /// Unified wallet + order ledger, newest first (unmodifiable).
  List<WalletTransaction> get transactions => _transactions;

  Holding? holdingOf(String symbol) => _holdings[symbol];

  int heldQuantity(String symbol) => _holdings[symbol]?.quantity ?? 0;

  /// Total brokerage saved across executed orders via 3-Month Zero Brokerage.
  Money get totalBrokerageSaved {
    var saved = Money.zero;
    for (final tx in _transactions) {
      if (tx.charges != null) saved += tx.charges!.brokerageSaved;
    }
    return saved;
  }

  /// All executed orders for [symbol], newest first.
  List<Order> ordersFor(String symbol) => List.unmodifiable([
        for (final order in _orders)
          if (order.symbol == symbol) order,
      ]);

  void load() {
    final snapshot = _repository.load();
    if (snapshot == null) return;
    _balance = snapshot.balance.isNegative ? Money.zero : snapshot.balance;
    _holdings = Map.unmodifiable({
      for (final h in snapshot.holdings)
        if (_prices.isKnown(h.symbol)) h.symbol: h,
    });
    _orders = List.unmodifiable(snapshot.orders);
    _transactions = List.unmodifiable(snapshot.transactions);
    notifyListeners();
  }

  /// Adds simulated funds to the wallet and records a ledger transaction.
  /// Returns `null` on success, or an inline validation error message.
  String? topUp({
    required Money amount,
    String method = 'UPI • Instant',
  }) {
    if (!amount.isPositive) return 'Top-up amount must be greater than ₹0';
    if (amount > maxTopUp) return 'Max ₹50,00,000 per top-up';

    final before = _balance;
    _balance += amount;
    final now = _clock();
    final tx = WalletTransaction(
      id: _nextId('TOP', now),
      type: WalletTransactionType.deposit,
      amount: amount,
      balanceBefore: before,
      balanceAfter: _balance,
      timestamp: now,
      method: method,
    );
    _transactions = List.unmodifiable([tx, ..._transactions]);
    _commit();
    return null;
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
    bool zeroBrokerage = true,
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

    final balanceBefore = _balance;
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
    final charges = TradeCharges.compute(
      side: side,
      tradeValue: value,
      zeroBrokerage: zeroBrokerage,
    );
    final order = Order(
      id: _nextId('ORD', now),
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      executedAt: now,
      balanceAfter: _balance,
      realizedPnl: realizedPnl,
      charges: charges,
    );
    final tx = WalletTransaction.fromOrder(order, balanceBefore);
    _holdings = Map.unmodifiable(holdings);
    _orders = List.unmodifiable([order, ..._orders]);
    _transactions = List.unmodifiable([tx, ..._transactions]);
    _commit();
    return OrderFilled(order);
  }

  /// Debug helper: restore starting cash and clear holdings/history.
  void reset() {
    _balance = initialBalance;
    _holdings = const {};
    _orders = const [];
    _transactions = const [];
    _commit();
  }

  /// Debits [amount] from the wallet for a mutual fund investment. Returns
  /// `false` if available balance is insufficient.
  bool debitCash(Money amount) {
    if (!amount.isPositive || amount > _balance) return false;
    _balance -= amount;
    _commit();
    return true;
  }

  /// Credits [amount] back to the wallet on mutual fund redemption.
  void creditCash(Money amount) {
    if (!amount.isPositive) return;
    _balance += amount;
    _commit();
  }

  String _nextId(String prefix, DateTime now) {
    _sequence = (_sequence + 1) % 1000;
    return '$prefix${now.millisecondsSinceEpoch.toRadixString(36).toUpperCase()}'
        '${_sequence.toString().padLeft(3, '0')}';
  }

  void _commit() {
    notifyListeners();
    unawaited(_repository.save(PortfolioSnapshot(
      balance: _balance,
      holdings: _holdings.values.toList(),
      orders: _orders,
      transactions: _transactions,
    )));
  }
}
