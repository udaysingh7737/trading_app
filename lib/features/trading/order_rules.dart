import '../../core/money/inr_format.dart';
import '../../core/money/money.dart';
import 'order.dart';

/// Result of parsing the quantity text field.
typedef QuantityParseResult = ({int? quantity, String? error});

/// Pure validation rules for an order ticket. Kept free of Flutter so it is
/// trivially unit-testable and reused both for live inline errors and for the
/// final check at submission time.
abstract final class OrderRules {
  static const int maxQuantity = 100000;

  /// Parses raw user input. Rejects empty, negative, zero, fractional,
  /// non-numeric and oversize quantities with a specific message.
  static QuantityParseResult parseQuantity(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return (quantity: null, error: 'Enter a quantity');
    if (text.startsWith('-')) {
      return (quantity: null, error: 'Quantity must be greater than zero');
    }
    if (text.contains('.')) {
      return (
        quantity: null,
        error: 'Only whole shares can be traded (no fractions)',
      );
    }
    if (!RegExp(r'^\d+$').hasMatch(text)) {
      return (quantity: null, error: 'Enter a valid whole number');
    }
    // Length guard before parsing avoids integer overflow on huge input.
    final digits = text.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > 9) return (quantity: null, error: _maxMessage);
    final quantity = int.parse(digits);
    if (quantity == 0) {
      return (quantity: null, error: 'Quantity must be at least 1');
    }
    if (quantity > maxQuantity) return (quantity: null, error: _maxMessage);
    return (quantity: quantity, error: null);
  }

  static final String _maxMessage =
      'Maximum ${formatQuantity(maxQuantity)} shares per order';

  /// Checks a parsed order against the account. Returns a user-facing error,
  /// or `null` if the order can be placed.
  static String? check({
    required String symbol,
    required OrderSide side,
    required int quantity,
    required Money price,
    required Money availableBalance,
    required int heldQuantity,
  }) {
    if (quantity <= 0) return 'Quantity must be at least 1';
    if (quantity > maxQuantity) return _maxMessage;
    if (!price.isPositive) return 'No valid price for $symbol right now';

    switch (side) {
      case OrderSide.buy:
        final value = price * quantity;
        if (value > availableBalance) {
          return 'Insufficient balance: order value ${formatInr(value)} '
              'exceeds available ${formatInr(availableBalance)}';
        }
      case OrderSide.sell:
        if (heldQuantity <= 0) return "You don't hold any $symbol shares";
        if (quantity > heldQuantity) {
          return 'You hold only ${formatQuantity(heldQuantity)} '
              '${heldQuantity == 1 ? 'share' : 'shares'} of $symbol';
        }
    }
    return null;
  }
}
