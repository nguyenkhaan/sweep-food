import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_summary.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/reports/data/repositories/report_repository_impl.dart';
import 'package:sweepfood/features/reports/domain/entities/waste_reduction_summary.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/presentation/controllers/suggestion_list_controller.dart';

part 'home_controller.g.dart';

/// How many dishes the Home preview fetches (full list is S-01).
const _homePreviewSuggestions = 2;

/// Aggregated data model for the H-01 Home Dashboard screen (Personal Kitchen Pulse).
class HomeDashboardData {
  const HomeDashboardData({
    required this.summary,
    required this.nearExpiryItems,
    required this.suggestions,
    required this.suggestionCount,
    this.weeklyPlan,
    this.rescueSummary,
  });

  final PantrySummary summary;
  final List<PantryItem> nearExpiryItems;
  final List<DishSuggestion> suggestions;
  final int suggestionCount;
  final MealPlan? weeklyPlan;
  final WasteReductionSummary? rescueSummary;

  int get wasteSavedCount => summary.wasteReductionCount;
  double? get wasteAvoidedKg => summary.wasteAvoidedKg;
  bool get isEmpty => summary.isEmpty;
}

/// Controller providing aggregated data for the H-01 Home Dashboard.
@riverpod
Future<HomeDashboardData> homeDashboard(Ref ref) async {
  final summary = await ref.watch(pantrySummaryProvider.future);
  final items = await ref.watch(pantryListControllerProvider.future);

  final nearExpiry = items.where((item) => item.isNearExpiry()).toList();

  var suggestions = const <DishSuggestion>[];
  var suggestionCount = 0;
  if (!summary.isEmpty) {
    try {
      final ranked = await ref.watch(suggestionListControllerProvider.future);
      suggestionCount = ranked.length;
      suggestions = ranked.take(_homePreviewSuggestions).toList();
    } catch (_) {
      suggestions = const [];
    }
  }

  MealPlan? weeklyPlan;
  try {
    weeklyPlan = await ref.watch(mealPlanControllerProvider.future);
  } catch (_) {
    weeklyPlan = null;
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

  return HomeDashboardData(
    summary: summary,
    nearExpiryItems: nearExpiry,
    suggestions: suggestions,
    suggestionCount: suggestionCount,
    weeklyPlan: weeklyPlan,
    rescueSummary: rescueSummary,
  );
}
