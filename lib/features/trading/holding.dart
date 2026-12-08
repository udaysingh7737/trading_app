import 'package:flutter/foundation.dart';

import '../../core/money/money.dart';

/// A position in one stock.
///
/// We store the **total invested amount** rather than an average price.
/// The average is derived (and rounded) only for display, so repeated buys
/// at different prices never accumulate rounding error.
@immutable
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.invested,
  }) : assert(quantity > 0);

  final String symbol;
  final int quantity;

  /// Total cost basis of the shares still held.
  final Money invested;

  /// Average cost per share, rounded to the nearest paisa.
  Money get averagePrice => invested.divideRounded(quantity);

  Money currentValue(Money ltp) => ltp * quantity;

  Money pnl(Money ltp) => currentValue(ltp) - invested;

  Percent pnlPercent(Money ltp) => Percent.ratio(pnl(ltp), invested);

  /// Adds [quantity] shares bought at [price].
  Holding buy(int quantity, Money price) => Holding(
        symbol: symbol,
        quantity: this.quantity + quantity,
        invested: invested + price * quantity,
      );

  /// Cost basis attributable to selling [quantity] shares (average-cost
  /// method). Selling everything releases exactly [invested].
  Money costOf(int quantity) => quantity == this.quantity
      ? invested
      : invested.scale(quantity, this.quantity);

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'quantity': quantity,
        'investedPaise': invested.paise,
      };

  factory Holding.fromJson(Map<String, dynamic> json) {
    final symbol = json['symbol'];
    final quantity = json['quantity'];
    final invested = json['investedPaise'];
    if (symbol is! String ||
        quantity is! int ||
        invested is! int ||
        quantity <= 0 ||
        invested < 0) {
      throw FormatException('Malformed holding', json);
    }
    return Holding(
      symbol: symbol,
      quantity: quantity,
      invested: Money.paise(invested),
    );
  }
}
