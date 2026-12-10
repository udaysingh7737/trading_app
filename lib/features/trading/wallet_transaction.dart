import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import 'order.dart';
import 'trade_charges.dart';

enum WalletTransactionType {
  deposit('Top Up'),
  buy('Buy Order'),
  sell('Sell Order');

  const WalletTransactionType(this.label);
  final String label;
}

/// Immutable ledger entry for wallet top-ups and executed orders.
@immutable
class WalletTransaction {
  const WalletTransaction({
    required this.id,
    required this.type,
    required this.amount,
    required this.balanceBefore,
    required this.balanceAfter,
    required this.timestamp,
    required this.method,
    this.symbol,
    this.quantity,
    this.unitPrice,
    this.realizedPnl,
    this.orderId,
    this.charges,
  });

  factory WalletTransaction.fromOrder(Order order, Money balanceBefore) =>
      WalletTransaction(
        id: 'TXN_${order.id}',
        type: order.side == OrderSide.buy
            ? WalletTransactionType.buy
            : WalletTransactionType.sell,
        amount: order.value,
        balanceBefore: balanceBefore,
        balanceAfter: order.balanceAfter,
        timestamp: order.executedAt,
        method: 'NSE Market Order',
        symbol: order.symbol,
        quantity: order.quantity,
        unitPrice: order.price,
        realizedPnl: order.realizedPnl,
        orderId: order.id,
        charges: order.charges,
      );

  factory WalletTransaction.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final typeName = json['type'];
    final amountPaise = json['amountPaise'];
    final beforePaise = json['balanceBeforePaise'];
    final afterPaise = json['balanceAfterPaise'];
    final ts = json['timestamp'];
    final method = json['method'];

    if (id is! String ||
        typeName is! String ||
        amountPaise is! int ||
        beforePaise is! int ||
        afterPaise is! int ||
        ts is! String ||
        method is! String) {
      throw const FormatException('Invalid wallet transaction');
    }

    final type = WalletTransactionType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => throw const FormatException('Unknown transaction type'),
    );
    final parsedTs = DateTime.tryParse(ts);
    if (parsedTs == null) throw const FormatException('Invalid timestamp');

    final pnl = json['realizedPnlPaise'];
    final unitPaise = json['unitPricePaise'];
    final rawCharges = json['charges'];

    return WalletTransaction(
      id: id,
      type: type,
      amount: Money.paise(amountPaise),
      balanceBefore: Money.paise(beforePaise),
      balanceAfter: Money.paise(afterPaise),
      timestamp: parsedTs,
      method: method,
      symbol: json['symbol'] as String?,
      quantity: json['quantity'] as int?,
      unitPrice: unitPaise is int ? Money.paise(unitPaise) : null,
      realizedPnl: pnl is int ? Money.paise(pnl) : null,
      orderId: json['orderId'] as String?,
      charges: rawCharges is Map<String, dynamic>
          ? TradeCharges.fromJson(rawCharges)
          : null,
    );
  }

  final String id;
  final WalletTransactionType type;
  final Money amount;
  final Money balanceBefore;
  final Money balanceAfter;
  final DateTime timestamp;
  final String method;
  final String? symbol;
  final int? quantity;
  final Money? unitPrice;
  final Money? realizedPnl;
  final String? orderId;
  final TradeCharges? charges;

  bool get isCredit =>
      type == WalletTransactionType.deposit ||
      type == WalletTransactionType.sell;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amountPaise': amount.paise,
        'balanceBeforePaise': balanceBefore.paise,
        'balanceAfterPaise': balanceAfter.paise,
        'timestamp': timestamp.toIso8601String(),
        'method': method,
        if (symbol != null) 'symbol': symbol,
        if (quantity != null) 'quantity': quantity,
        if (unitPrice != null) 'unitPricePaise': unitPrice!.paise,
        if (realizedPnl != null) 'realizedPnlPaise': realizedPnl!.paise,
        if (orderId != null) 'orderId': orderId,
        if (charges != null) 'charges': charges!.toJson(),
      };
}
