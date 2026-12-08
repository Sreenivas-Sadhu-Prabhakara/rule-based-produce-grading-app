import 'package:flutter_test/flutter_test.dart';
import 'package:produce_grader/domain/fixed.dart';

void main() {
  group('parseScaled', () {
    test('reads whole and decimal numbers exactly', () {
      expect(parseScaled('12', 1), 120);
      expect(parseScaled('12.5', 1), 125);
      expect(parseScaled(' 0.1 ', 1), 1);
      expect(parseScaled('.5', 1), 5);
      expect(parseScaled('1,250.75', 2), 125075);
      expect(parseScaled('412.5', 3), 412500);
    });

    test('rejects what it cannot read exactly', () {
      expect(parseScaled('', 1), isNull);
      expect(parseScaled('.', 1), isNull);
      expect(parseScaled('12.55', 1), isNull, reason: 'too many decimals');
      expect(parseScaled('-3', 1), isNull);
      expect(parseScaled('1e3', 1), isNull);
      expect(parseScaled('abc', 0), isNull);
      expect(parseScaled('1234567890123', 0), isNull);
    });
  });

  test('formatScaled pads and places the point', () {
    expect(formatScaled(125, 1), '12.5');
    expect(formatScaled(5, 2), '0.05');
    expect(formatScaled(0, 3), '0.000');
    expect(formatScaled(42, 0), '42');
    expect(formatScaled(-150, 2), '-1.50');
  });

  test('divRoundHalfUp rounds halves up', () {
    expect(divRoundHalfUp(5, 2), 3);
    expect(divRoundHalfUp(4, 3), 1);
    expect(divRoundHalfUp(5, 3), 2);
    expect(divRoundHalfUp(0, 7), 0);
  });

  test('parseScaledList splits on spaces, commas and lines', () {
    expect(parseScaledList('52, 48 50\n47;46', 0), [52, 48, 50, 47, 46]);
    expect(parseScaledList('13.8 14.1', 1), [138, 141]);
    expect(parseScaledList('', 0), isEmpty);
    expect(parseScaledList('52 x', 0), isNull);
  });

  test('formatMoney groups thousands', () {
    expect(formatMoney(123456789, '₹'), '₹1,234,567.89');
    expect(formatMoney(2400, '₱'), '₱24.00');
    expect(formatMoney(5, '₹'), '₹0.05');
  });
}
