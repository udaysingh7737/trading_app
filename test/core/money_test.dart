import 'package:flutter_test/flutter_test.dart';
import 'package:trading_app/core/money/inr_format.dart';
import 'package:trading_app/core/money/money.dart';

void main() {
  group('Money', () {
    test('has no floating point drift', () {
      // 0.1 + 0.2 != 0.3 with doubles; it must be exact here.
      expect(Money.parse('0.10') + Money.parse('0.20'), Money.parse('0.30'));

      var total = Money.zero;
      for (var i = 0; i < 1000; i++) {
        total += Money.parse('0.10');
      }
      expect(total, const Money.rupees(100));
    });

    test('parses rupee strings exactly', () {
      expect(Money.parse('1234').paise, 123400);
      expect(Money.parse('1,234.5').paise, 123450);
      expect(Money.parse('1234.05').paise, 123405);
      expect(Money.parse('-12.05').paise, -1205);
      expect(() => Money.parse('1.234'), throwsFormatException);
      expect(() => Money.parse('abc'), throwsFormatException);
      expect(() => Money.parse(''), throwsFormatException);
    });

    test('quantity × price is exact', () {
      expect(Money.parse('2945.55') * 37, Money.parse('108985.35'));
    });

    test('divideRounded rounds half away from zero', () {
      expect(const Money.paise(5).divideRounded(2), const Money.paise(3));
      expect(const Money.paise(-5).divideRounded(2), const Money.paise(-3));
      expect(const Money.paise(4).divideRounded(3), const Money.paise(1));
      expect(() => const Money.paise(4).divideRounded(0), throwsArgumentError);
    });

    test('scale multiplies before dividing', () {
      // ₹100 invested over 3 shares, selling 1 → cost removed ₹33.33
      expect(const Money.rupees(100).scale(1, 3), const Money.paise(3333));
      expect(const Money.rupees(100).scale(2, 3), const Money.paise(6667));
    });
  });

  group('Percent', () {
    test('ratio is rounded to hundredths', () {
      expect(
        Percent.ratio(const Money.rupees(1), const Money.rupees(3)),
        const Percent.hundredths(3333),
      );
      expect(
        Percent.ratio(const Money.rupees(-2), const Money.rupees(3)),
        const Percent.hundredths(-6667),
      );
      expect(Percent.ratio(const Money.rupees(5), Money.zero), Percent.zero);
    });
  });

  group('formatting', () {
    test('uses Indian digit grouping', () {
      expect(groupIndian(0), '0');
      expect(groupIndian(999), '999');
      expect(groupIndian(1000), '1,000');
      expect(groupIndian(100000), '1,00,000');
      expect(groupIndian(12345678), '1,23,45,678');
    });

    test('formats rupees with sign handling', () {
      expect(formatInr(const Money.paise(123456789)), '₹12,34,567.89');
      expect(formatInr(const Money.paise(-505)), '-₹5.05');
      expect(formatInr(const Money.paise(505), signed: true), '+₹5.05');
      expect(formatInr(Money.zero, signed: true), '₹0.00');
    });

    test('formats percentages', () {
      expect(formatPercent(const Percent.hundredths(123)), '+1.23%');
      expect(formatPercent(const Percent.hundredths(-7)), '-0.07%');
      expect(formatPercent(Percent.zero), '0.00%');
    });
  });
}
