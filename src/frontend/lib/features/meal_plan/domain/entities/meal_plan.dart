import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

part 'meal_plan.freezed.dart';

/// M-01 weekly menu. `weekStart` is always a Monday (date-only).
@freezed
abstract class MealPlan with _$MealPlan {
  const MealPlan._();

  const factory MealPlan({
    required DateTime weekStart,
    @Default(<MealPlanEntry>[]) List<MealPlanEntry> entries,

    /// The backend plan id backing this week (null only in tests that build a
    /// [MealPlan] directly) — needed by Shopping List's `generate {meal_plan_id}`.
    String? id,
  }) = _MealPlan;

  /// The Monday of the week containing [d].
  static DateTime weekStartOf(DateTime d) {
    final dateOnly = d.dateOnly;
    return dateOnly.subtract(Duration(days: dateOnly.weekday - 1));
  }

  List<DateTime> get days => [
    for (var i = 0; i < 7; i++) weekStart.add(Duration(days: i)),
  ];

  MealPlanEntry? entryAt(DateTime day, MealSlot slot) {
    for (final e in entries) {
      if (e.isAt(day, slot)) return e;
    }
    return null;
  }

  bool countsForDay(DateTime day, MealSlot slot) => entries.any(
    (e) => e.isAt(day, slot) && e.status != MealPlanItemStatus.skipped,
  );

  List<MealPlanEntry> entriesAt(DateTime day, MealSlot slot) =>
      entries.where((entry) => entry.isAt(day, slot)).toList();

  int get filledCount => entries.length;

  /// Add a dish, or replace only the same persisted item.
  MealPlan withEntry(MealPlanEntry entry) => copyWith(
    entries: [
      for (final e in entries)
        if (e.id != entry.id) e,
      entry,
    ],
  );

  MealPlan withoutEntry(DateTime day, MealSlot slot, {String? itemId}) {
    final matches = entriesAt(day, slot);
    if (itemId == null && matches.length > 1) {
      throw StateError('Choose the dish to remove');
    }
    final id = itemId ?? matches.firstOrNull?.id;
    return copyWith(entries: entries.where((entry) => entry.id != id).toList());
  }
}
