import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/core/utils/extensions/date_time_x.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

part 'meal_plan_entry.freezed.dart';

/// The planned meals per day (M-01 grid columns). Backend enum has 4 values
/// (`BREAKFAST|LUNCH|DINNER|SNACK`).
enum MealSlot {
  breakfast('BREAKFAST'),
  lunch('LUNCH'),
  dinner('DINNER'),
  snack('SNACK');

  const MealSlot(this.wire);
  final String wire;

  String label(AppL10n l10n) => switch (this) {
    MealSlot.breakfast => l10n.mealSlotBreakfast,
    MealSlot.lunch => l10n.mealSlotLunch,
    MealSlot.dinner => l10n.mealSlotDinner,
    MealSlot.snack => l10n.mealSlotSnack,
  };

  static MealSlot fromWire(String? v) => MealSlot.values.firstWhere(
    (s) => s.wire == v,
    orElse: () => MealSlot.lunch,
  );
}

const _vietnamOffset = Duration(hours: 7);

/// Calendar date (not an instant), matching the API's `planned_for` field.
DateTime vietnamMealDate(DateTime instant) {
  final local = instant.toUtc().add(_vietnamOffset);
  return DateTime(local.year, local.month, local.day);
}

/// Exclusive end of this meal's planning window, expressed as a UTC instant.
DateTime mealSlotDeadline(DateTime day, MealSlot slot) {
  final (hour, minute) = switch (slot) {
    MealSlot.breakfast => (12, 0),
    MealSlot.lunch => (18, 30),
    MealSlot.dinner || MealSlot.snack => (24, 0),
  };
  return DateTime.utc(day.year, day.month, day.day, hour, minute)
      .subtract(_vietnamOffset);
}

bool mealSlotHasPassed(DateTime day, MealSlot slot, {DateTime? now}) =>
    !(now ?? DateTime.now()).isBefore(mealSlotDeadline(day, slot));

/// Persisted state of one scheduled dish, not of the recipe as a whole.
enum MealPlanItemStatus {
  planned('PLANNED'),
  completed('COMPLETED'),
  skipped('SKIPPED');

  const MealPlanItemStatus(this.wire);
  final String wire;

  String label(AppL10n l10n) => switch (this) {
    planned => l10n.mealStatusPlanned,
    completed => l10n.mealStatusCompleted,
    skipped => l10n.mealStatusSkipped,
  };

  static MealPlanItemStatus fromWire(String? v) => MealPlanItemStatus.values
      .firstWhere((s) => s.wire == v, orElse: () => MealPlanItemStatus.planned);
}

/// One filled cell of the weekly grid — a `meal-plans/{id}/items/{item_id}`
/// row. [id] is the backend item id (needed for PATCH/DELETE, and later for
/// `/cooking/*`'s `meal_plan_item_id`).
@freezed
abstract class MealPlanEntry with _$MealPlanEntry {
  const MealPlanEntry._();

  const factory MealPlanEntry({
    required String id,
    required DateTime date,
    required MealSlot slot,
    required String dishId,
    required double servings,
    @Default(MealPlanItemStatus.planned) MealPlanItemStatus status,
    String? dishName,

    /// Known only for the lifetime of the session the dish was assigned in —
    /// the backend item has no image field, so this is lost on reload
    /// (nothing currently renders it).
    String? dishImageUrl,
  }) = _MealPlanEntry;

  bool isAt(DateTime day, MealSlot s) => slot == s && date.isSameDay(day);

  String servingsLabel(AppL10n l10n) => l10n.homeMealServings(servings);
}
