import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import '../../core/persistence/json_store.dart';
import 'holding.dart';
import 'order.dart';

@immutable
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.balance,
    required this.holdings,
    required this.orders,
  });

  final Money balance;
  final List<Holding> holdings;

  /// Newest first.
  final List<Order> orders;
}

/// Wallet, holdings and order history are written as **one** document so a
/// crash can never persist e.g. a debited balance without its holding.
class PortfolioRepository {
  PortfolioRepository(this._store);

  static const storageKey = 'portfolio.v1';

  /// Bound the stored history so the document can't grow forever.
  static const int maxStoredOrders = 500;

  final JsonStore _store;

  PortfolioSnapshot? load() {
    final json = _store.read(storageKey);
    if (json == null) return null;
    try {
      final balance = json['balancePaise'];
      final holdings = json['holdings'];
      final orders = json['orders'];
      if (balance is! int || holdings is! List || orders is! List) {
        throw const FormatException('portfolio');
      }
      return PortfolioSnapshot(
        balance: Money.paise(balance),
        holdings: [
          for (final h in holdings)
            if (h is Map<String, dynamic>) Holding.fromJson(h),
        ],
        orders: [
          for (final o in orders)
            if (o is Map<String, dynamic>) Order.fromJson(o),
        ],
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
      });
}
