import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_ledger.dart';
import 'package:sweepfood/features/pantry/domain/entities/inventory_timeline.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

void main() {
  final day = DateTime(2026, 12, 7, 11);
  InventoryLedgerEntry row(
    String id, {
    String? session = 'cook',
    String? recipe = 'r',
    String? title,
    String? purchase,
    String batch = 'A',
    int sec = 0,
    double before = 20,
    double delta = -10,
    MeasurementUnit unit = MeasurementUnit.gram,
    LedgerEventType type = LedgerEventType.cookingConsumption,
  }) => InventoryLedgerEntry(
    id: id,
    inventoryBatchId: batch,
    ingredientId: 'chicken',
    ingredientName: 'Thịt gà (gà ta)',
    eventType: type,
    quantityBefore: before,
    quantityDelta: delta,
    quantityAfter: before + delta,
    unit: unit,
    createdAt: day.add(Duration(seconds: sec)),
    cookingSessionId: session,
    recipeId: recipe,
    recipeName: title,
    shoppingSessionId: purchase,
  );
  test(
    'replayed pages and repeated deductions on one lot do not inflate FIFO totals',
    () {
      final a = row('1', before: 12, delta: -2, title: 'Canh gà');
      final events = inventoryTimeline([
        row(
          '3',
          batch: 'B',
          before: 0.078,
          delta: -0.078,
          unit: MeasurementUnit.kilogram,
        ),
        a,
        row('2', before: 10, delta: -10, sec: 1),
        a,
      ]).values.single;
      final line = events.single.lines.single;
      expect(events.single.context, 'Nấu Canh gà');
      expect(line.name, 'Thịt gà');
      expect(line.unit, MeasurementUnit.gram);
      expect([line.before, line.change, line.after], [90, -90, 0]);
      expect(line.depleted, isTrue);
    },
  );
  test('separate sessions, dates and incompatible units stay distinct', () {
    final days = inventoryTimeline([
      row('a'),
      row('b', session: 'other'),
      row('c', unit: MeasurementUnit.piece),
      row('d', sec: 86400),
    ]);
    expect(days.length, 2);
    expect(days.values.last.length, 2);
    expect(
      days.values.last.where((e) => e.lines.length == 2).single.context,
      'Phiên nấu ăn',
    );
  });
  test(
    'legacy fallback uses at most five seconds, never chains or guesses missing recipe IDs',
    () {
      final events = inventoryTimeline([
        for (final n in [0, 5, 10]) row('$n', session: null, sec: n),
        row('x', session: null, recipe: null),
        row('y', session: null, recipe: null),
      ]).values.single;
      expect(events.length, 4);
    },
  );
  test(
    'two trips on one cart do not merge; manual changes to the same batch remain separate',
    () {
      final events = inventoryTimeline([
        for (final key in ['a', 'b', 'c'])
          row(
            key,
            purchase: key == 'c' ? 'trip2' : 'trip1',
            type: LedgerEventType.initialStock,
          ),
        row('d', type: LedgerEventType.manualAdjustment),
        row('e', type: LedgerEventType.moved),
      ]).values.single;
      expect(events.where((e) => e.kind == MovementKind.intake).length, 2);
      expect(events.where((e) => e.grouped).single.context, 'Nhập từ Mua sắm');
      expect(events.where((e) => e.kind == MovementKind.manual).length, 2);
    },
  );
}
