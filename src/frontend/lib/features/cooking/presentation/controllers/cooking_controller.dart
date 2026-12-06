import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/config/app_config_provider.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_preview_dto.dart';
import 'package:sweepfood/features/cooking/data/repositories/cooking_repository_impl.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/dishes/data/repositories/recipe_availability_repository.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

part 'cooking_controller.g.dart';

/// Drives the post-cook flow: preview → session → complete → expose the
/// [CookResult] for the D-05 / D-07 screen. Applying the result also
/// refreshes the pantry list, so the Home waste count picks it up.
///
/// Kept alive: the confirming widget (a bottom sheet) only `read`s this, so an
/// auto-dispose provider would be torn down mid-request.
@Riverpod(keepAlive: true)
class CookingController extends _$CookingController {
  int _safetyRevision = 0;
  int? _previewRevision;
  CookingPreview? _reviewedPreview;
  int _pantryRevision = 0;
  List<Map<String, dynamic>>? _localExpected;
  int _previewRequest = 0;

  @override
  CookResult? build() {
    ref.listen(safetySyncControllerProvider, (_, __) {
      _safetyRevision++;
      _reviewedPreview = null;
    });
    ref.listen(sessionControllerProvider, (_, __) {
      _safetyRevision++;
      _reviewedPreview = null;
    });
    ref.listen(pantryListControllerProvider, (_, __) {
      _pantryRevision++;
      _reviewedPreview = null;
    });
    return null;
  }

  void _requireSafety(int revision) {
    if (!ref.mounted || revision != _safetyRevision || !ref.read(safetyActionsAllowedProvider)) {
      throw StateError('Safety preferences are not confirmed');
    }
  }

  /// The backend's `/cooking/*` endpoints only accept a `meal_plan_item_id` —
  /// there's no "cook this recipe right now" without one. The Dish-detail
  /// "Đã nấu món này" button has no meal-plan step in its UI, so this
  /// transparently creates a hidden item in today's plan first. **This is an
  /// unreviewed product assumption**: auto-creating hidden meal-plan items
  /// may affect reporting and statistics.
  Future<CookingPreview> previewForDish({
    required String dishId,
    required double servings,
  }) async {
    final request = ++_previewRequest;
    _reviewedPreview = null;
    final revision = _safetyRevision;
    _requireSafety(revision);
    if (!isUuid(dishId)) {
      if (!ref.read(appConfigProvider).backend.isMock) {
        throw StateError('Local cooking requires the mock backend');
      }
      final profile = ref.read(sessionControllerProvider).asData!.value!.user.nutritionProfile;
      if (profile.diet != DietaryPreference.balanced ||
          profile.allergies.isNotEmpty || profile.healthConditions.isNotEmpty ||
          profile.dislikedIngredients.isNotEmpty) {
        throw StateError('Local recipe cannot be verified against safety preferences');
      }
      final preview = await _buildLocalPreview(dishId, servings, request);
      _requireSafety(revision);
      if (request != _previewRequest) throw StateError('Cooking preview is stale');
      _reviewedPreview = preview;
      _previewRevision = revision;
      return preview;
    }

    final mealPlanRepo = ref.read(mealPlanRepositoryProvider);
    final weekStart = MealPlan.weekStartOf(DateTime.now());
    final planRes = await mealPlanRepo.forWeek(weekStart);
    _requireSafety(revision);
    final plan = planRes.valueOrThrow;
    final today = DateTime.now();

    // Reuse this dish's still-planned item from today instead of stacking a
    // new hidden one on every tap; otherwise take a free slot (never overwrite
    // a meal the user planned themselves).
    MealPlanEntry? entry;
    var created = false;
    for (final slot in _slotsFromNow()) {
      final existing = plan.entryAt(today, slot);
      if (existing != null &&
          existing.dishId == dishId &&
          existing.status == MealPlanItemStatus.planned) {
        entry = existing;
        break;
      }
    }
    if (entry != null) {
      if (entry.servings != servings) {
        final updated = await mealPlanRepo.updateEntry(
          weekStart: plan.weekStart,
          itemId: entry.id,
          dishId: dishId,
          servings: servings,
        );
        entry = updated.valueOrThrow;
      }
    } else {
      final freeSlot = _slotsFromNow()
          .where((s) => plan.entryAt(today, s) == null)
          .firstOrNull;
      if (freeSlot == null) {
        throw StateError('Hôm nay đã kín các bữa trong thực đơn.');
      }
      final entryRes = await mealPlanRepo.addEntry(
        weekStart: plan.weekStart,
        date: today,
        slot: freeSlot,
        dishId: dishId,
        servings: servings,
      );
      entry = entryRes.valueOrThrow;
      created = true;
    }

    _requireSafety(revision);
    final preview = await previewForItem(entry.id);
    _requireSafety(revision);
    if (created && preview.hasMissingIngredients) {
      // Not cookable: don't leave a phantom planned meal behind.
      await mealPlanRepo.removeEntry(
        weekStart: plan.weekStart,
        itemId: entry.id,
      );
    }
    return preview;
  }

  /// Same as [previewForDish] but for an existing meal-plan item (M-01 →
  /// "Đã nấu" on a planned slot — not wired to any screen yet).
  Future<CookingPreview> previewForItem(String mealPlanItemId) async {
    final request = ++_previewRequest;
    _reviewedPreview = null;
    final revision = _safetyRevision;
    _requireSafety(revision);
    final res = await ref
        .read(cookingRepositoryProvider)
        .preview(mealPlanItemId);
    final preview = res.valueOrThrow;
    if (_hasUnknownRequirements(preview)) {
      throw StateError('Cooking preview has unknown ingredients');
    }
    _requireSafety(revision);
    if (request != _previewRequest) throw StateError('Cooking preview is stale');
    _reviewedPreview = preview;
    _previewRevision = revision;
    return preview;
  }

  Future<CookingPreview> _buildLocalPreview(
    String dishId,
    double servings,
    int request,
  ) async {
    if (!servings.isFinite || servings <= 0 || servings != servings.truncateToDouble()) {
      throw StateError('Cooking servings are unknown');
    }
    final pantry = await ref.read(pantryListControllerProvider.future);
    final pantryRevision = _pantryRevision;
    final result = await ref
        .read(recipeAvailabilityRepositoryProvider)
        .fetch(dishId, servings.toInt());
    if (!ref.mounted || pantryRevision != _pantryRevision) {
      throw StateError('Cooking preview is stale');
    }
    final availability = result.valueOrThrow;
    if (availability.recipeId != dishId ||
        availability.servings != servings ||
        availability.items.isEmpty ||
        availability.items.any((item) => !item.isOptional && item.state == AvailabilityState.unknown)) {
      throw StateError('Recipe availability is unknown');
    }
    final required = availability.items.where((item) => !item.isOptional).toList();
    if (availability.items.map((item) => item.id).toSet().length != availability.items.length) {
      throw StateError('Recipe ingredient identity is ambiguous');
    }
    if (required.isEmpty || required.any((item) =>
        item.id.isEmpty ||
        item.name.trim().isEmpty ||
        item.requiredQuantity == null ||
        !item.requiredQuantity!.isFinite ||
        item.requiredQuantity! <= 0 ||
        item.availableQuantity == null ||
        !item.availableQuantity!.isFinite ||
        item.availableQuantity! < 0 ||
        item.missingQuantity == null ||
        !item.missingQuantity!.isFinite ||
        item.missingQuantity! < 0 ||
        (item.state == AvailabilityState.shortage && item.missingQuantity! <= 0) ||
        (item.state == AvailabilityState.sufficient && item.missingQuantity! != 0))) {
      throw StateError('Recipe availability is incomplete');
    }
    final missing = [
      for (final item in required)
        if (item.state == AvailabilityState.shortage)
          MissingIngredientPreview(
            recipeIngredientId: item.id,
            ingredientName: item.name,
            missingQuantity: item.missingQuantity!,
            unit: MeasurementUnit.fromWire(item.unit),
          ),
    ];
    final itemsById = {for (final item in availability.items) item.id: item};
    final pantryById = {for (final item in pantry) item.id: item};
    final covered = <String, double>{};
    final byBatch = <String, double>{};
    final deductions = <ProposedDeduction>[];
    final expected = <Map<String, dynamic>>[];
    for (final allocation in availability.proposedDeductions) {
      final ingredient = itemsById[allocation.recipeIngredientId];
      final batch = pantryById[allocation.batchId];
      if (ingredient == null || batch == null ||
          allocation.masterIngredientId == null ||
          allocation.masterIngredientId != batch.ingredientId ||
          batch.status != PantryItemStatus.active ||
          (batch.daysUntilExpiry != null && batch.daysUntilExpiry! < 0) ||
          !allocation.quantity.isFinite || allocation.quantity <= 0) {
        throw StateError('Recipe batch allocation is unknown');
      }
      final deduction = ProposedDeductionDto(
        recipeIngredientId: allocation.recipeIngredientId,
        batchId: allocation.batchId,
        quantity: allocation.quantity,
        unit: allocation.unit,
        masterIngredientId: allocation.masterIngredientId,
      ).toEntity();
      final recipeUnit = MeasurementUnit.fromWire(ingredient.unit);
      final factor = _unitConversion(deduction.unit, recipeUnit);
      if (factor == null || deduction.unit != batch.unit) {
        throw StateError('Recipe batch units are incompatible');
      }
      byBatch[batch.id] = (byBatch[batch.id] ?? 0) + allocation.quantity;
      if (byBatch[batch.id]! > batch.quantity + 1e-8) {
        throw StateError('Recipe batch allocation exceeds stock');
      }
      covered[ingredient.id] = (covered[ingredient.id] ?? 0) + allocation.quantity * factor;
      deductions.add(deduction);
      expected.add({
        'recipe_ingredient_id': allocation.recipeIngredientId,
        'master_ingredient_id': allocation.masterIngredientId,
        'batch_id': allocation.batchId,
        'quantity': allocation.quantity,
        'unit': allocation.unit,
      });
    }
    if (missing.isEmpty && required.any((item) =>
        ((covered[item.id] ?? 0) - item.requiredQuantity!).abs() > 1e-6)) {
      throw StateError('Recipe batch allocation is incomplete');
    }
    if (request != _previewRequest) throw StateError('Cooking preview is stale');
    _localExpected = expected;
    final dish = getLocalDish(dishId);
    return CookingPreview(
      mealPlanItemId: 'local-$dishId',
      recipeId: dishId,
      recipeName: dish.name,
      servings: servings,
      scaledIngredients: [
        for (final item in required)
          ScaledPreviewIngredient(
            recipeIngredientId: item.id,
            ingredientName: item.name,
            quantity: item.requiredQuantity,
            unit: MeasurementUnit.fromWire(item.unit),
          ),
      ],
      proposedDeductions: deductions,
      missingIngredients: missing,
    );
  }

  double? _unitConversion(MeasurementUnit from, MeasurementUnit to) {
    if (from == to && from != MeasurementUnit.other) return 1;
    if (from.isWeight && to.isWeight) {
      return (from == MeasurementUnit.kilogram ? 1000.0 : 1.0) /
          (to == MeasurementUnit.kilogram ? 1000.0 : 1.0);
    }
    if (from.isVolume && to.isVolume) {
      return (from == MeasurementUnit.liter ? 1000.0 : 1.0) /
          (to == MeasurementUnit.liter ? 1000.0 : 1.0);
    }
    return null;
  }

  /// Today's slots, the one matching the current hour first.
  static List<MealSlot> _slotsFromNow() {
    final first = _slotForNow();
    return [first, ...MealSlot.values.where((s) => s != first)];
  }

  static MealSlot _slotForNow() {
    final h = DateTime.now().hour;
    if (h < 10) return MealSlot.breakfast;
    if (h < 15) return MealSlot.lunch;
    if (h < 20) return MealSlot.dinner;
    return MealSlot.snack;
  }

  Future<CookResult> confirm({
    required CookingPreview preview,
    required CookMode mode,
    required String dishName,
    List<ConsumptionLine>? consumptions,
  }) async {
    final revision = _safetyRevision;
    _requireSafety(revision);
    if (!identical(preview, _reviewedPreview) || _previewRevision != revision) {
      throw StateError('Cooking preview is stale');
    }
    if (preview.hasMissingIngredients || _hasUnknownRequirements(preview)) {
      throw StateError('Cooking preview has missing or unknown ingredients');
    }
    _reviewedPreview = null;
    String sessionId;
    if (!isUuid(preview.recipeId)) {
      if (!ref.read(appConfigProvider).backend.isMock || _localExpected == null) {
        throw StateError('Mock cooking is unavailable');
      }
      final before = ref.read(pantryListControllerProvider).asData?.value;
      if (before == null) throw StateError('Pantry is unavailable');
      final completed = await ref.read(cookingRepositoryProvider).completeMock(
        preview, mode, _localExpected!, consumptions: consumptions,
      );
      final updated = completed.valueOrThrow;
      if (!ref.mounted) throw StateError('Cooking controller is unavailable');
      final byId = {for (final item in before) item.id: item};
      final changes = <PantryChange>[
        for (final item in updated)
          if (byId[item.id] case final previous?)
            PantryChange(
              name: previous.name,
              unit: previous.unit,
              before: previous.quantity,
              after: item.quantity,
              nearExpiryUsed: previous.isNearExpiry(),
              pantryItemId: item.id,
            ),
      ];
      final result = CookResult(
        dishId: preview.recipeId,
        dishName: dishName.isEmpty ? preview.recipeName : dishName,
        sessionId: 'local-${DateTime.now().millisecondsSinceEpoch}',
        changes: changes,
        updatedPantryItems: [for (final item in updated) if (item.quantity > 0) item],
        depletedItemIds: [for (final item in updated) if (item.quantity <= 0) item.id],
        nearExpiryUsedCount: changes.where((change) => change.nearExpiryUsed).length,
        wasteAvoidedGrams: changes.where((change) => change.nearExpiryUsed && change.unit.isWeight)
            .fold<double>(0, (sum, change) => sum + (change.before - change.after) *
                (change.unit == MeasurementUnit.kilogram ? 1000 : 1)),
      );
      ref.read(pantryListControllerProvider.notifier).applyCookChanges(
        updated: result.updatedPantryItems, depletedIds: result.depletedItemIds,
      );
      ref.invalidate(pantryListControllerProvider);
      state = result;
      return result;
    } else {
      final repo = ref.read(cookingRepositoryProvider);
      final sessionRes = await repo.createSession(preview.mealPlanItemId);
      sessionId = sessionRes.valueOrThrow;
      _requireSafety(revision);

      final completeRes = await repo.complete(
        sessionId,
        mode,
        consumptions: consumptions,
      );
      completeRes.fold((f) => throw f, (_) {});
    }
    _requireSafety(revision);

    final result = _buildResult(
      preview: preview,
      mode: mode,
      consumptions: consumptions,
      sessionId: sessionId,
      dishName: dishName,
    );

    ref
        .read(pantryListControllerProvider.notifier)
        .applyCookChanges(
          updated: result.updatedPantryItems,
          depletedIds: result.depletedItemIds,
        );
    if (isUuid(preview.recipeId)) {
      ref.invalidate(pantryListControllerProvider);
    }

    state = result;
    return result;
  }

  bool _hasUnknownRequirements(CookingPreview preview) =>
      preview.scaledIngredients.isEmpty ||
      preview.scaledIngredients.any((ingredient) =>
          ingredient.ingredientName.trim().isEmpty ||
          ingredient.unit == MeasurementUnit.other ||
          ingredient.quantity == null ||
          !ingredient.quantity!.isFinite ||
          ingredient.quantity! <= 0) ||
      preview.proposedDeductions.any((deduction) =>
          deduction.batchId.isEmpty ||
          deduction.unit == MeasurementUnit.other ||
          !deduction.quantity.isFinite ||
          deduction.quantity <= 0);

  /// The backend doesn't document a `/complete` response body, so the
  /// before/after breakdown is derived from [preview]'s `proposed_deductions`
  /// cross-referenced against the pantry list already loaded in the app.
  CookResult _buildResult({
    required CookingPreview preview,
    required CookMode mode,
    List<ConsumptionLine>? consumptions,
    required String sessionId,
    required String dishName,
  }) {
    final pantryItems =
        ref.read(pantryListControllerProvider).asData?.value ?? const [];
    final byId = {for (final i in pantryItems) i.id: i};

    final byBatch = <String, List<ProposedDeduction>>{};
    for (final deduction in preview.proposedDeductions) {
      (byBatch[deduction.batchId] ??= []).add(deduction);
    }
    final changes = <PantryChange>[];
    for (final entry in byBatch.entries) {
      final deductions = entry.value;
      final item = byId[entry.key];
      final proposed = deductions.fold<double>(0, (sum, d) => sum + d.quantity);
      final before = item?.quantity ?? proposed;
      final used = switch (mode) {
        CookMode.exact => proposed,
        CookMode.half => proposed / 2,
        CookMode.all => before,
        CookMode.custom => deductions.fold<double>(
          0, (sum, d) => sum + (_customQuantity(consumptions, d) ?? d.quantity),
        ),
      };
      final after = (before - used).clamp(0, double.infinity).toDouble();
      changes.add(PantryChange(
        name: item?.name ?? 'Nguyên liệu',
        unit: item?.unit ?? deductions.first.unit,
        before: before,
        after: after,
        nearExpiryUsed: item?.isNearExpiry() ?? false,
        pantryItemId: entry.key,
      ));
    }

    final updatedPantryItems = <PantryItem>[];
    final depletedIds = <String>[];
    for (final c in changes) {
      final item = c.pantryItemId == null ? null : byId[c.pantryItemId];
      if (item == null) continue;
      if (c.after <= 0) {
        depletedIds.add(item.id);
      } else {
        updatedPantryItems.add(item.copyWith(quantity: c.after));
      }
    }

    final nearExpiryUsedCount = changes.where((c) => c.nearExpiryUsed).length;
    final wasteAvoidedGrams = changes
        .where((c) => c.nearExpiryUsed && c.unit.isWeight)
        .fold<double>(
          0,
          (sum, c) =>
              sum +
              (c.before - c.after) *
                  (c.unit == MeasurementUnit.kilogram ? 1000 : 1),
        );

    return CookResult(
      dishId: preview.recipeId,
      dishName: dishName.isEmpty ? preview.recipeName : dishName,
      sessionId: sessionId,
      changes: changes,
      updatedPantryItems: updatedPantryItems,
      depletedItemIds: depletedIds,
      nearExpiryUsedCount: nearExpiryUsedCount,
      wasteAvoidedGrams: wasteAvoidedGrams,
    );
  }

  double? _customQuantity(
    List<ConsumptionLine>? consumptions,
    ProposedDeduction d,
  ) {
    if (consumptions == null) return null;
    for (final c in consumptions) {
      if (c.batchId == d.batchId &&
          c.recipeIngredientId == d.recipeIngredientId) {
        return c.quantity;
      }
    }
    return null;
  }
}
