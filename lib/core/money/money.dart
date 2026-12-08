import 'package:flutter/foundation.dart';

/// Integer division that rounds half away from zero (commercial rounding).
///
/// `divRoundHalfAway(5, 2) == 3`, `divRoundHalfAway(-5, 2) == -3`.
int divRoundHalfAway(int numerator, int denominator) {
  if (denominator == 0) {
    throw ArgumentError.value(denominator, 'denominator', 'must not be zero');
  }
  final negative = (numerator < 0) != (denominator < 0);
  final n = numerator.abs();
  final d = denominator.abs();
  final quotient = n ~/ d;
  final remainder = n - quotient * d;
  final rounded = remainder * 2 >= d ? quotient + 1 : quotient;
  return negative ? -rounded : rounded;
}

/// An amount of Indian Rupees, stored as a whole number of **paise**.
///
/// Every monetary value in the app (prices, balances, order values, P&L) is a
/// [Money]. Arithmetic is integer-only, so there is no floating-point drift:
/// `₹0.10 + ₹0.20` is exactly `₹0.30`, and `qty × LTP` is exact.
///
/// The only place rounding can happen is an explicit division
/// ([divideRounded], [scale]) — e.g. computing an average cost — and those
/// round half away from zero to the nearest paisa.
@immutable
class Money implements Comparable<Money> {
  const Money.paise(this.paise);

  const Money.rupees(int rupees) : paise = rupees * 100;

  /// Parses a rupee string such as `"1234"`, `"1,234.5"` or `"-12.05"`.
  ///
  /// At most two decimal places are accepted. Throws [FormatException]
  /// for anything else. No doubles are involved.
  factory Money.parse(String input) {
    final normalized = input.replaceAll(',', '').trim();
    final match = _pattern.firstMatch(normalized);
    if (match == null) {
      throw FormatException('Invalid rupee amount', input);
    }
    final negative = match.group(1) != null;
    final rupees = int.parse(match.group(2)!);
    final fraction = int.parse((match.group(3) ?? '').padRight(2, '0'));
    final paise = rupees * 100 + fraction;
    return Money.paise(negative ? -paise : paise);
  }

  static final RegExp _pattern = RegExp(r'^(-)?(\d{1,13})(?:\.(\d{1,2}))?$');

  static const Money zero = Money.paise(0);

  final int paise;

  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;
  bool get isPositive => paise > 0;

  Money operator +(Money other) => Money.paise(paise + other.paise);
  Money operator -(Money other) => Money.paise(paise - other.paise);
  Money operator -() => Money.paise(-paise);

  /// Multiplies by a whole number, e.g. `ltp * quantity`. Always exact.
  Money operator *(int factor) => Money.paise(paise * factor);

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  Money abs() => Money.paise(paise.abs());

  /// Divides by [divisor], rounding to the nearest paisa (half away from 0).
  Money divideRounded(int divisor) =>
      Money.paise(divRoundHalfAway(paise, divisor));

  /// Returns `this × numerator / denominator`, rounded to the nearest paisa.
  ///
  /// The multiplication happens before the division, so precision is only
  /// lost once.
  Money scale(int numerator, int denominator) =>
      Money.paise(divRoundHalfAway(paise * numerator, denominator));

  static Money max(Money a, Money b) => a >= b ? a : b;
  static Money min(Money a, Money b) => a <= b ? a : b;

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  /// Plain decimal representation (`-1234.50`), used for debugging/logs.
  /// Use `formatInr` from `inr_format.dart` for UI.
  @override
  String toString() {
    final abs = paise.abs();
    final sign = paise < 0 ? '-' : '';
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }
}

/// A percentage stored as whole **hundredths of a percent** (basis points).
///
/// `Percent.hundredths(1234)` is `12.34%`.
@immutable
class Percent implements Comparable<Percent> {
  const Percent.hundredths(this.hundredths);

  /// `part / whole × 100`, rounded to 0.01%. Returns 0% when [whole] is zero.
  factory Percent.ratio(Money part, Money whole) {
    if (whole.isZero) return zero;
    return Percent.hundredths(divRoundHalfAway(part.paise * 10000, whole.paise));
  }

  static const Percent zero = Percent.hundredths(0);

  final int hundredths;

  bool get isNegative => hundredths < 0;
  bool get isPositive => hundredths > 0;

  @override
  int compareTo(Percent other) => hundredths.compareTo(other.hundredths);

  @override
  bool operator ==(Object other) =>
      other is Percent && other.hundredths == hundredths;

  @override
  int get hashCode => hundredths.hashCode;

  @override
  String toString() {
    final abs = hundredths.abs();
    final sign = hundredths < 0 ? '-' : '';
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}%';
  }
}
