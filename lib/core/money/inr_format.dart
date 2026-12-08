import 'money.dart';

// Formatting helpers for Indian conventions (lakh/crore digit grouping).
//
// Implemented by hand rather than via `intl` so the output is deterministic
// across platforms/locales and never goes through a `double`.

/// Groups digits the Indian way: `1234567` → `12,34,567`.
String groupIndian(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  if (digits.length <= 3) return negative ? '-$digits' : digits;

  final lastThree = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  final grouped = '${groups.join(',')},$lastThree';
  return negative ? '-$grouped' : grouped;
}

/// `₹12,34,567.80`. With [signed], positive values get a leading `+`.
String formatInr(Money amount, {bool signed = false, bool symbol = true}) {
  final abs = amount.paise.abs();
  final body =
      '${symbol ? '₹' : ''}${groupIndian(abs ~/ 100)}.${(abs % 100).toString().padLeft(2, '0')}';
  if (amount.isNegative) return '-$body';
  if (signed && amount.isPositive) return '+$body';
  return body;
}

/// `+1.23%` / `-0.40%` / `0.00%`.
String formatPercent(Percent percent, {bool signed = true}) {
  final abs = percent.hundredths.abs();
  final body = '${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}%';
  if (percent.isNegative) return '-$body';
  if (signed && percent.isPositive) return '+$body';
  return body;
}

/// Share counts: `100000` → `1,00,000`.
String formatQuantity(int quantity) => groupIndian(quantity);

String _two(int v) => v.toString().padLeft(2, '0');

/// `14:05:09`
String formatTime(DateTime time) =>
    '${_two(time.hour)}:${_two(time.minute)}:${_two(time.second)}';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// `08 Dec 2026, 14:05:09`
String formatDateTime(DateTime time) =>
    '${_two(time.day)} ${_months[time.month - 1]} ${time.year}, ${formatTime(time)}';
