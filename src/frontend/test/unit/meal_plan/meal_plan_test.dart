import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

void main() {
  test('Sunday meals close at Vietnam cutoffs, including the week rollover', () {
    final sunday = DateTime(2026, 12, 13);
    for (final (slot, utcCutoff) in [
      (MealSlot.breakfast, DateTime.utc(2026, 12, 13, 5)),
      (MealSlot.lunch, DateTime.utc(2026, 12, 13, 11, 30)),
      (MealSlot.dinner, DateTime.utc(2026, 12, 13, 17)),
      (MealSlot.snack, DateTime.utc(2026, 12, 13, 17)),
    ]) {
      expect(mealSlotHasPassed(sunday, slot, now: utcCutoff.subtract(const Duration(microseconds: 1))), isFalse);
      expect(mealSlotHasPassed(sunday, slot, now: utcCutoff), isTrue);
    }
    final monday = vietnamMealDate(DateTime.utc(2026, 12, 13, 17));
    expect(MealPlan.weekStartOf(monday), DateTime(2026, 12, 14));
    expect(mealSlotHasPassed(monday, MealSlot.breakfast, now: DateTime.utc(2026, 12, 13, 17)), isFalse);
  });

  test('weekStartOf() returns the Monday of the week', () {
    // 2026-08-31 is a Monday; 2026-09-03 is the Thursday of the same week.
    expect(MealPlan.weekStartOf(DateTime(2026, 8, 31)), DateTime(2026, 8, 31));
    expect(MealPlan.weekStartOf(DateTime(2026, 9, 3)), DateTime(2026, 8, 31));
    expect(MealPlan.weekStartOf(DateTime(2026, 9, 6)), DateTime(2026, 8, 31));
  });

  test('days spans the 7-day week', () {
    final plan = MealPlan(weekStart: DateTime(2026, 8, 31));
    expect(plan.days.first, DateTime(2026, 8, 31));
    expect(plan.days.last, DateTime(2026, 9, 6));
    expect(plan.days, hasLength(7));
  });

  test('multiple dishes in a meal are updated and removed by ID only', () {
    final day = DateTime(2026, 12, 12);
    final first = MealPlanEntry(id: 'one', date: day, slot: MealSlot.lunch, dishId: 'd1', servings: 1);
    final second = first.copyWith(id: 'two', dishId: 'd2');
    var plan = MealPlan(weekStart: MealPlan.weekStartOf(day)).withEntry(first).withEntry(second);
    expect(plan.entriesAt(day, MealSlot.lunch), hasLength(2));
    plan = plan.withEntry(second.copyWith(dishId: 'd3'));
    expect(plan.entries.first.dishId, 'd1');
    expect(plan.entries.last.dishId, 'd3');
    expect(() => plan.withoutEntry(day, MealSlot.lunch), throwsStateError);
    expect(plan.withoutEntry(day, MealSlot.lunch, itemId: 'two').entries, [first]);
  });

  test('withEntry replaces the cell, withoutEntry clears it', () {
    final monday = DateTime(2026, 8, 31);
    var plan = MealPlan(weekStart: monday);

    plan = plan.withEntry(
      MealPlanEntry(
        id: 'item-1',
        date: monday,
        slot: MealSlot.lunch,
        dishId: 'd1',
        servings: 2,
      ),
    );
    expect(plan.entryAt(monday, MealSlot.lunch)?.dishId, 'd1');

    // Same cell → replace, not append.
    plan = plan.withEntry(
      MealPlanEntry(
        id: 'item-1',
        date: monday,
        slot: MealSlot.lunch,
        dishId: 'd2',
        servings: 2,
      ),
    );
    expect(plan.filledCount, 1);
    expect(plan.entryAt(monday, MealSlot.lunch)?.dishId, 'd2');

    plan = plan.withoutEntry(monday, MealSlot.lunch);
    expect(plan.entryAt(monday, MealSlot.lunch), isNull);
    expect(plan.filledCount, 0);
  });
}
