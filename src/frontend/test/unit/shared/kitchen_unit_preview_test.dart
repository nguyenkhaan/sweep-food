import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/shared/domain/kitchen_unit_preview.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

void main() {
  group('kitchenUnitPreview', () {
    test('returns null for canonical backend-stored units', () {
      for (final unit in const [
        MeasurementUnit.gram,
        MeasurementUnit.kilogram,
        MeasurementUnit.milliliter,
        MeasurementUnit.liter,
        MeasurementUnit.piece,
        MeasurementUnit.pack,
        MeasurementUnit.other,
      ]) {
        expect(
          kitchenUnitPreview(
            quantity: 2,
            unit: unit,
            ingredientName: 'Khoai tây',
          ),
          isNull,
        );
      }
    });

    test('previews gram conversion for mapped root/fruit ingredients', () {
      expect(
        kitchenUnitPreview(
          quantity: 1,
          unit: MeasurementUnit.root,
          ingredientName: 'Khoai tây',
        ),
        'Sẽ quy đổi khi lưu: 1 củ ≈ 120 g',
      );
      expect(
        kitchenUnitPreview(
          quantity: 0,
          unit: MeasurementUnit.root,
          ingredientName: 'khoai tây',
        ),
        '1 củ ≈ 120 g (tự quy đổi khi lưu)',
      );
      expect(
        kitchenUnitPreview(
          quantity: 3,
          unit: MeasurementUnit.fruit,
          ingredientName: 'Cà chua',
        ),
        'Sẽ quy đổi khi lưu: 3 quả ≈ 330 g',
      );
    });

    test('previews piece conversion for unmapped root/fruit ingredients', () {
      expect(
        kitchenUnitPreview(
          quantity: 2,
          unit: MeasurementUnit.root,
          ingredientName: 'Khoai lang',
        ),
        'Khi lưu sẽ chuyển thành 2 cái',
      );
      expect(
        kitchenUnitPreview(
          quantity: 0,
          unit: MeasurementUnit.fruit,
          ingredientName: 'Bơ',
        ),
        'Đơn vị quả sẽ lưu thành cái cho nguyên liệu này',
      );
    });

    test('previews spoon conversion to g when mapped and ml when unmapped', () {
      expect(
        kitchenUnitPreview(
          quantity: 2,
          unit: MeasurementUnit.teaspoon,
          ingredientName: 'Đường (đường kính)',
        ),
        'Sẽ quy đổi khi lưu: 2 muỗng cà phê ≈ 8,4 g',
      );
      expect(
        kitchenUnitPreview(
          quantity: 2,
          unit: MeasurementUnit.tablespoon,
          ingredientName: 'Sữa tươi không đường',
        ),
        'Sẽ quy đổi khi lưu: 2 muỗng canh ≈ 30 ml',
      );
    });

    test('previews OTHER fallback to phần for bunch/box/bottle/can/slice', () {
      for (final unit in const [
        MeasurementUnit.bunch,
        MeasurementUnit.box,
        MeasurementUnit.bottle,
        MeasurementUnit.can,
        MeasurementUnit.slice,
      ]) {
        expect(
          kitchenUnitPreview(
            quantity: 1,
            unit: unit,
            ingredientName: 'Rau muống',
          ),
          'Khi lưu sẽ chuyển thành 1 phần',
        );
      }
    });
  });
}
