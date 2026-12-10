import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import '../../core/persistence/json_store.dart';
import 'holding.dart';
import 'order.dart';
import 'wallet_transaction.dart';

@immutable
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.balance,
    required this.holdings,
    required this.orders,
    this.transactions = const [],
  });

  final Money balance;
  final List<Holding> holdings;

  /// Newest first.
  final List<Order> orders;

  /// Newest first.
  final List<WalletTransaction> transactions;
}

/// Wallet, holdings, orders and ledger transactions are written as **one**
/// document so a crash can never persist e.g. a debited balance without its
/// holding.
class PortfolioRepository {
  PortfolioRepository(this._store);

  static const storageKey = 'portfolio.v1';

  /// Bound the stored history so the document can't grow forever.
  static const int maxStoredOrders = 500;
  static const int maxStoredTransactions = 500;

  final JsonStore _store;

  PortfolioSnapshot? load() {
    final json = _store.read(storageKey);
    if (json == null) return null;
    try {
      final balance = json['balancePaise'];
      final holdings = json['holdings'];
      final orders = json['orders'];
      final transactions = json['transactions'];
      if (balance is! int || holdings is! List || orders is! List) {
        throw const FormatException('portfolio');
      }
      final parsedOrders = [
        for (final o in orders)
          if (o is Map<String, dynamic>) Order.fromJson(o),
      ];
      final parsedTransactions = transactions is List
          ? [
              for (final t in transactions)
                if (t is Map<String, dynamic>) WalletTransaction.fromJson(t),
            ]
          : [
              for (final o in parsedOrders)
                WalletTransaction.fromOrder(
                  o,
                  o.side == OrderSide.buy
                      ? o.balanceAfter + o.value
                      : o.balanceAfter - o.value,
                ),
            ];
      return PortfolioSnapshot(
        balance: Money.paise(balance),
        holdings: [
          for (final h in holdings)
            if (h is Map<String, dynamic>) Holding.fromJson(h),
        ],
        orders: parsedOrders,
        transactions: parsedTransactions,
      );
    } on FormatException catch (e) {
      debugPrint('PortfolioRepository: discarding unreadable data ($e)');
      return null;
    }
  }

  Future<void> save(PortfolioSnapshot snapshot) => _store.write(storageKey, {
        'balancePaise': snapshot.balance.paise,
        'holdings': [for (final h in snapshot.holdings) h.toJson()],
        'orders': [
          for (final o in snapshot.orders.take(maxStoredOrders)) o.toJson(),
        ],
        'transactions': [
          for (final t
              in snapshot.transactions.take(maxStoredTransactions))
            t.toJson(),
        ],
      });
}
