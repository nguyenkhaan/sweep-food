import 'package:riverpod_annotation/riverpod_annotation.dart';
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
    this.rescueSummary,
  });

  final List<PantryItem> nearExpiryItems;
  final AsyncValue<List<DishSuggestion>> suggestions;
  final Map<PantryHealth, int> health;
  int get ingredientCount => health.values.fold(0, (sum, count) => sum + count);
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

  // Keep the recommendation state intact: an empty response is not a failed
  // request, and a slow recommendation must not hold the pantry behind it.
  final suggestions = health.isEmpty
      ? const AsyncData<List<DishSuggestion>>([])
      : ref.watch(suggestionListControllerProvider);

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
    nearExpiryItems: nearExpiry,
    suggestions: suggestions,
    health: health,
    rescueSummary: rescueSummary,
  );
}
