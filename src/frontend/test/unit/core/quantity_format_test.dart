import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/utils/formatters/quantity_format.dart';

void main() {
  group('formatQuantityInput', () {
    test('returns empty string for zero or negative values', () {
      expect(formatQuantityInput(0), '');
      expect(formatQuantityInput(0.0), '');
      expect(formatQuantityInput(-5), '');
    });

    test('formats whole numbers as integers without trailing .0', () {
      expect(formatQuantityInput(300.0), '300');
      expect(formatQuantityInput(1.0), '1');
      expect(formatQuantityInput(42), '42');
    });

    test('keeps significant decimals without trailing zeroes', () {
      expect(formatQuantityInput(1.5), '1.5');
      expect(formatQuantityInput(0.25), '0.25');
      expect(formatQuantityInput(2.500), '2.5');
    });
  });
}
