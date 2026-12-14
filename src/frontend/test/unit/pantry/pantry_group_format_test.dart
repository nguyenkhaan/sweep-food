import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_group_format.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/l10n/app_localizations_vi.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

PantryItem _lot(
  String id,
  double qty,
  MeasurementUnit unit, {
  PantrySource source = PantrySource.manual,
}) => PantryItem(
  id: id,
  ingredientId: 'ing-1',
  name: 'Dưa chuột',
  category: '',
  quantity: qty,
  unit: unit,
  storageTier: StorageTier.fridge,
  addedAt: DateTime(2026, 12, 14),
  source: source,
  status: PantryItemStatus.active,
);

void main() {
  final l10n = AppL10nVi();

  group('formatGroupedQuantities', () {
    test('combines gram and kilogram batches into one total', () {
      expect(
        formatGroupedQuantities([
          _lot('a', 1, MeasurementUnit.kilogram),
          _lot('b', 3000, MeasurementUnit.gram),
        ], l10n),
        '4 kg',
      );
      expect(
        formatGroupedQuantities([
          _lot('a', 500, MeasurementUnit.gram),
          _lot('b', 1, MeasurementUnit.kilogram),
        ], l10n),
        '1,5 kg',
      );
      expect(
        formatGroupedQuantities([
          _lot('a', 240, MeasurementUnit.gram),
          _lot('b', 600, MeasurementUnit.gram),
          _lot('c', 120, MeasurementUnit.gram),
        ], l10n),
        '960 g',
      );
    });

    test('combines ml and liter batches into one volume total', () {
      expect(
        formatGroupedQuantities([
          _lot('a', 500, MeasurementUnit.milliliter),
          _lot('b', 1, MeasurementUnit.liter),
        ], l10n),
        '1,5 lít',
      );
    });

    test('joins incompatible units cleanly with +', () {
      expect(
        formatGroupedQuantities([
          _lot('a', 600, MeasurementUnit.gram),
          _lot('b', 2, MeasurementUnit.piece),
        ], l10n),
        '600 g + 2 cái',
      );
    });
  });
}
