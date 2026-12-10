import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';
import 'trade_charges.dart';

enum OrderSide {
  buy('Buy'),
  sell('Sell');

  const OrderSide(this.label);
  final String label;

  static OrderSide fromName(String name) => switch (name) {
        'buy' => OrderSide.buy,
        'sell' => OrderSide.sell,
        _ => throw FormatException('Unknown order side', name),
      };
}

/// An executed (filled) market order.
@immutable
class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.executedAt,
    required this.balanceAfter,
    this.realizedPnl,
    this.charges,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// The LTP at the moment of submission.
  final Money price;
  final DateTime executedAt;

  /// Wallet balance immediately after this order.
  final Money balanceAfter;

  /// For sells: proceeds minus the average cost of the shares sold.
  final Money? realizedPnl;

  /// Brokerage and statutory NSE charge breakdown for this trade.
  final TradeCharges? charges;

  /// `quantity × price`, exact.
  Money get value => price * quantity;

  Map<String, dynamic> toJson() => {
        'id': id,
        'symbol': symbol,
        'side': side.name,
        'quantity': quantity,
        'pricePaise': price.paise,
        'executedAt': executedAt.millisecondsSinceEpoch,
        'balanceAfterPaise': balanceAfter.paise,
        if (realizedPnl != null) 'realizedPnlPaise': realizedPnl!.paise,
        if (charges != null) 'charges': charges!.toJson(),
      };

  factory Order.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final symbol = json['symbol'];
    final side = json['side'];
    final quantity = json['quantity'];
    final price = json['pricePaise'];
    final executedAt = json['executedAt'];
    final balanceAfter = json['balanceAfterPaise'];
    final realized = json['realizedPnlPaise'];
    final rawCharges = json['charges'];
    if (id is! String ||
        symbol is! String ||
        side is! String ||
        quantity is! int ||
        price is! int ||
        executedAt is! int ||
        balanceAfter is! int ||
        (realized != null && realized is! int)) {
      throw FormatException('Malformed order', json);
    }
    return Order(
      id: id,
      symbol: symbol,
      side: OrderSide.fromName(side),
      quantity: quantity,
      price: Money.paise(price),
      executedAt: DateTime.fromMillisecondsSinceEpoch(executedAt),
      balanceAfter: Money.paise(balanceAfter),
      realizedPnl: realized is int ? Money.paise(realized) : null,
      charges: rawCharges is Map<String, dynamic>
          ? TradeCharges.fromJson(rawCharges)
          : null,
    );
  }
}
