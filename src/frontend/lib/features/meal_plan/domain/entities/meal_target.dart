import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

/// The user's explicit choice; an occupied meal is never replaced implicitly.
class MealTarget {
  const MealTarget({
    required this.date,
    required this.slot,
    this.reuseItemId,
    this.replaceItemId,
  });
  final DateTime date;
  final MealSlot slot;
  final String? reuseItemId;
  final String? replaceItemId;
}
