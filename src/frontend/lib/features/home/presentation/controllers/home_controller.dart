import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/dishes/data/repositories/dish_repository_impl.dart';
import 'package:sweepfood/features/dishes/domain/entities/dish.dart';
import 'package:sweepfood/features/dishes/presentation/controllers/dish_detail_controller.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/reports/data/repositories/report_repository_impl.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';

part 'home_controller.g.dart';

/// Aggregated data model for the H-01 Home Dashboard screen (Personal Kitchen Pulse).
class HomeDashboardData {
  const HomeDashboardData({
    required this.nearExpiryItems,
    required this.suggestions,
    this.health = const {},
    this.readyCount,
    this.plannedDishes = const {},
    this.readyPercentByPortion = const {},
    this.weeklyPlan,
    this.rescueSummary,
  });

  final List<PantryItem> nearExpiryItems;
  final List<DishSuggestion> suggestions;
  final Map<PantryHealth, int> health;
  final int? readyCount;
  final Map<String, Dish> plannedDishes;
  final Map<(String, int), int> readyPercentByPortion;
  int get ingredientCount => health.values.fold(0, (sum, count) => sum + count);
  final MealPlan? weeklyPlan;
  final WasteReductionSummary? rescueSummary;

  bool get isEmpty => health.isEmpty;
}

/// Controller providing aggregated data for the H-01 Home Dashboard.
@riverpod
Future<HomeDashboardData> homeDashboard(Ref ref) async {
  final items = await ref.watch(pantryListControllerProvider.future);

  final groups = pantryHealthGroups(items);
  final health = <PantryHealth, int>{};
  for (final bucket in groups.values) {
    health.update(bucket, (old) => old + 1, ifAbsent: () => 1);
  }
  final urgent = items.where(isRescueBatch).toList()
    ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));
  final seen = <String>{};
  final nearExpiry = urgent.where((i) => seen.add(pantryIdentity(i))).toList();

  var suggestions = const <DishSuggestion>[];
  int? readyCount;
  if (health.isNotEmpty) {
    try {
      final ranked = await ref.watch(suggestionListControllerProvider.future);
      suggestions = ranked;
      readyCount = ranked.where((dish) => dish.toBuyCount == 0).length;
    } catch (_) {
      suggestions = const [];
    }
  }

  MealPlan? weeklyPlan;
  try {
    final selectedPlan = await ref.watch(mealPlanControllerProvider.future);
    final currentWeek = MealPlan.weekStartOf(DateTime.now());
    weeklyPlan = selectedPlan.weekStart == currentWeek
        ? selectedPlan
        : (await ref.watch(mealPlanRepositoryProvider).forWeek(currentWeek))
              .valueOrThrow;
  } catch (_) {
    weeklyPlan = null;
  }

  final plannedDishes = {for (final s in suggestions) s.id: s.dish};
  final now = DateTime.now();
  final missing = {
    for (final entry in weeklyPlan?.entries ?? const <MealPlanEntry>[])
      if (entry.isAt(now, entry.slot) &&
          entry.slot != MealSlot.snack &&
          entry.status != MealPlanItemStatus.skipped &&
          !plannedDishes.containsKey(entry.dishId))
        entry.dishId,
  };
  final readyPercentByPortion = <(String, int), int>{};
  final portions = {
    for (final entry in weeklyPlan?.entries ?? const <MealPlanEntry>[])
      if (entry.isAt(now, entry.slot) && entry.slot != MealSlot.snack &&
          entry.status == MealPlanItemStatus.planned && entry.servings > 0 &&
          entry.servings == entry.servings.truncateToDouble())
        (entry.dishId, entry.servings.toInt()),
  };
  final stockLookup = Future.wait(portions.map((portion) async {
    try {
      final stock = await ref.watch(recipeAvailabilityProvider(portion).future);
      final percent = stock?.mainReadyPercent;
      if (percent != null) readyPercentByPortion[portion] = percent;
    } catch (_) {
      // An unavailable stock check must not hide the planned meal.
    }
  }));
  if (missing.isNotEmpty) {
    final repo = ref.watch(dishRepositoryProvider);
    await Future.wait(
      missing.map((id) async {
        final result = await repo.getById(id);
        result.fold((_) {}, (dish) {
          plannedDishes[id] = dish;
        });
      }),
    );
  }

  WasteReductionSummary? rescueSummary;
  try {
    final res = await ref
        .watch(reportRepositoryProvider)
        .wasteReduction(ReportPeriod.month);
    rescueSummary = res.getOrElse((_) => throw StateError('unavailable'));
  } catch (_) {
    rescueSummary = null;
  }

  await stockLookup;
  return HomeDashboardData(
    nearExpiryItems: nearExpiry,
    suggestions: suggestions,
    health: health,
    readyCount: readyCount,
    plannedDishes: plannedDishes,
    readyPercentByPortion: readyPercentByPortion,
    weeklyPlan: weeklyPlan,
    rescueSummary: rescueSummary,
  );
}
