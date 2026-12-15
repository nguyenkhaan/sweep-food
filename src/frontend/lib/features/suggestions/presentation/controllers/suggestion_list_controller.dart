import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/suggestions/data/datasources/suggestion_remote_data_source.dart';
import 'package:sweepfood/features/suggestions/data/repositories/suggestion_repository_impl.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/features/suggestions/domain/entities/suggestion_request.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

part 'suggestion_list_controller.g.dart';

final aiServiceHealthProvider = FutureProvider.autoDispose(
  (ref) => SuggestionRemoteDataSource(ref.watch(apiClientProvider)).health(),
);

typedef CookableSuggestionQuery = ({
  List<PantryItem> items,
  String prompt,
  String? alternativeToRecipeId,
});

/// Recommendations for the exact pantry selection made on the Pantry screen.
/// This is separate from [suggestionListControllerProvider], which represents
/// the user's entire active pantry.
final cookableSuggestionProvider = FutureProvider.autoDispose
    .family<List<DishSuggestion>, CookableSuggestionQuery>((ref, query) async {
      ref.watch(
        sessionControllerProvider.select(
          (session) => session.asData?.value?.user,
        ),
      );
      if (!ref.watch(safetyActionsAllowedProvider)) {
        throw StateError('Safety preferences are not confirmed');
      }
      final request = SuggestionRequest(
        alternativeToRecipeId: query.alternativeToRecipeId,
        pantryItems: query.items
            .where(_isIngredient)
            .map(_pantryItemToRecommendationDraft)
            .toList(),
        prompt: query.prompt.trim().isEmpty ? null : query.prompt.trim(),
        limit: AppConstants.maxSuggestions,
      );
      final result = await ref
          .watch(suggestionRepositoryProvider)
          .fetch(request);
      return result.valueOrThrow;
    });

RecommendationPantryItemDraft _pantryItemToRecommendationDraft(
  PantryItem item,
) {
  final double? quantityG = switch (item.unit) {
    MeasurementUnit.kilogram => item.quantity * 1000.0,
    MeasurementUnit.gram || MeasurementUnit.milliliter => item.quantity,
    MeasurementUnit.liter => item.quantity * 1000.0,
    _ => null,
  };
  final expiryDate = item.expiryDate;
  return RecommendationPantryItemDraft(
    name: item.name,
    code: item.ingredientId,
    quantityG: quantityG != null && quantityG > 0 ? quantityG : null,
    hoursToExpire: expiryDate == null ? null : expiryDate.difference(DateTime.now()).inMilliseconds / Duration.millisecondsPerHour,
  );
}

/// UI filter state for S-01. Maps to a [SuggestionRequest] for the API.
class SuggestionFilter {
  const SuggestionFilter({
    this.mealType,
    this.dietaryPreference,
    this.prompt = '',
    this.ingredientId,
  });

  /// `null` = "Tất cả".
  final MealType? mealType;
  final DietaryPreference? dietaryPreference;
  final String prompt;
  final String? ingredientId;

  SuggestionFilter copyWith({
    MealType? mealType,
    DietaryPreference? dietaryPreference,
    String? prompt,
    String? ingredientId,
    bool clearMealType = false,
    bool clearDietaryPreference = false,
    bool clearIngredientId = false,
  }) {
    return SuggestionFilter(
      mealType: clearMealType ? null : mealType ?? this.mealType,
      dietaryPreference: clearDietaryPreference
          ? null
          : dietaryPreference ?? this.dietaryPreference,
      prompt: prompt ?? this.prompt,
      ingredientId: clearIngredientId
          ? null
          : ingredientId ?? this.ingredientId,
    );
  }

  SuggestionRequest toRequest({
    List<RecommendationPantryItemDraft> pantryDrafts = const [],
  }) => SuggestionRequest(
    pantryItems: pantryDrafts,
    mealType: mealType,
    dietaryPreference: dietaryPreference,
    prompt: prompt.isNotEmpty ? prompt : null,
    limit: AppConstants.maxSuggestions,
  );
}

@riverpod
class SuggestionFilterController extends _$SuggestionFilterController {
  @override
  SuggestionFilter build() {
    // Pantry sets the prompt before the Suggestions tab has its first listener.
    // Retain it through that navigation gap, but reset it on account changes.
    ref.keepAlive();
    ref.watch(
      sessionControllerProvider.select(
        (session) => session.asData?.value?.user.id,
      ),
    );
    return const SuggestionFilter();
  }

  void setPrompt(String prompt, {String? ingredientId}) => state = state.copyWith(
    prompt: prompt,
    ingredientId: ingredientId,
    clearIngredientId: ingredientId == null,
  );

  void clearPrompt() => state = state.copyWith(
    prompt: '',
    clearIngredientId: true,
  );

  void toggleMeal(MealType meal) => state = state.mealType == meal
      ? state.copyWith(clearMealType: true)
      : state.copyWith(mealType: meal);

  void togglePreference(DietaryPreference pref) =>
      state = state.dietaryPreference == pref
      ? state.copyWith(clearDietaryPreference: true)
      : state.copyWith(dietaryPreference: pref);
}

bool _isIngredient(PantryItem item) =>
    item.usable && item.source != PantrySource.cooked;

// Share the unfiltered request between Home and Suggestions without exposing
// the current ingredient query to the dashboard.
final pantrySuggestionsProvider =
    FutureProvider.autoDispose<List<DishSuggestion>>(
      (ref) => _fetchSuggestions(ref, const SuggestionFilter()),
    );

List<RecommendationPantryItemDraft> _draftsForFilter(
  List<PantryItem> usablePantry,
  SuggestionFilter filter,
) {
  final q = filter.prompt.trim();
  final qLower = q.toLowerCase();
  final targetId = filter.ingredientId?.trim();
  if (q.isEmpty && (targetId == null || targetId.isEmpty)) {
    return usablePantry.map(_pantryItemToRecommendationDraft).toList();
  }

  var matched = (targetId != null && targetId.isNotEmpty)
      ? usablePantry.where((item) => item.ingredientId == targetId).toList()
      : <PantryItem>[];
  if (matched.isEmpty && qLower.isNotEmpty) {
    matched = usablePantry
        .where((item) => item.name.trim().toLowerCase() == qLower)
        .toList();
  }
  if (matched.isEmpty && qLower.isNotEmpty) {
    matched = usablePantry.where((item) {
      final name = item.name.trim().toLowerCase();
      return name.contains(qLower) || qLower.contains(name);
    }).toList();
  }
  if (matched.isNotEmpty) {
    return matched.map(_pantryItemToRecommendationDraft).toList();
  }
  if (q.isEmpty) return const [];
  return [
    RecommendationPantryItemDraft(
      name: q,
      code: (targetId != null && targetId.isNotEmpty) ? targetId : null,
    ),
  ];
}

Future<List<DishSuggestion>> _fetchSuggestions(
  Ref ref,
  SuggestionFilter filter,
) async {
  ref.watch(
    sessionControllerProvider.select((session) {
      final user = session.asData?.value?.user;
      if (user == null) return null;
      final np = user.nutritionProfile;
      final rawNp = NutritionProfile.fromPreferencesMap(user.rawPreferences);
      String safetyPart(NutritionProfile p) =>
          '${p.diet.wire}|'
          '${p.allergies.map((a) => a.wire).join(',')}|'
          '${p.healthConditions.map((c) => c.wire).join(',')}|'
          '${p.dislikedIngredients.join(',')}';
      return '${user.id}|${safetyPart(np)}|${safetyPart(rawNp)}';
    }),
  );
  if (!ref.watch(safetyActionsAllowedProvider)) {
    throw StateError('Safety preferences are not confirmed');
  }
  final repository = ref.watch(suggestionRepositoryProvider);
  final pantryItems = await ref.watch(pantryListControllerProvider.future);
  if (!ref.mounted) return const [];
  final drafts = _draftsForFilter(
    pantryItems.where(_isIngredient).toList(),
    filter,
  );
  final res = await repository.fetch(filter.toRequest(pantryDrafts: drafts));
  return res.fold((f) => throw f, (list) => list);
}

@riverpod
class SuggestionListController extends _$SuggestionListController {
  @override
  Future<List<DishSuggestion>> build() async {
    final filter = ref.watch(suggestionFilterControllerProvider);
    if (filter.prompt.trim().isEmpty &&
        (filter.ingredientId == null || filter.ingredientId!.trim().isEmpty) &&
        filter.mealType == null &&
        filter.dietaryPreference == null) {
      return ref.watch(pantrySuggestionsProvider.future);
    }
    return _fetchSuggestions(ref, filter);
  }

  Future<void> refresh() async {
    ref.invalidate(pantrySuggestionsProvider);
    ref.invalidateSelf();
    await future;
  }
}
