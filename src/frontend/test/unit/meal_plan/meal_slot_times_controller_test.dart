import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_slot_times_controller.dart';

void main() {
  test('MealSlotTimesController loads defaults, persists updates, and resets', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    final initial = container.read(mealSlotTimesProvider);
    expect(initial[MealSlot.breakfast], const TimeOfDay(hour: 7, minute: 0));
    expect(initial[MealSlot.lunch], const TimeOfDay(hour: 12, minute: 0));
    expect(initial[MealSlot.dinner], const TimeOfDay(hour: 18, minute: 30));
    expect(initial[MealSlot.snack], isNull);

    await container
        .read(mealSlotTimesProvider.notifier)
        .setTime(MealSlot.breakfast, const TimeOfDay(hour: 6, minute: 45));
    await container
        .read(mealSlotTimesProvider.notifier)
        .setTime(MealSlot.snack, const TimeOfDay(hour: 15, minute: 15));

    // Re-create container to prove SharedPreferences persistence works.
    final reloaded = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(reloaded.dispose);
    final persisted = reloaded.read(mealSlotTimesProvider);
    expect(persisted[MealSlot.breakfast], const TimeOfDay(hour: 6, minute: 45));
    expect(persisted[MealSlot.snack], const TimeOfDay(hour: 15, minute: 15));

    await reloaded.read(mealSlotTimesProvider.notifier).resetDefaults();
    final reset = reloaded.read(mealSlotTimesProvider);
    expect(reset[MealSlot.breakfast], const TimeOfDay(hour: 7, minute: 0));
    expect(reset[MealSlot.snack], isNull);
  });
}
