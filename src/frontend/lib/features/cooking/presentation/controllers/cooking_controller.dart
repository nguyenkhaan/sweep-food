import 'dart:async';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/config/app_config_provider.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_preview_dto.dart';
import 'package:sweepfood/features/cooking/data/repositories/cooking_repository_impl.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_completion.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_history_controller.dart';
import 'package:sweepfood/features/dishes/data/repositories/recipe_availability_repository.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';
import 'package:sweepfood/features/dishes/domain/entities/recipe_availability.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_target.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_plan_controller.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/reports/presentation/controllers/reports_controller.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';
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
    // Loading and the first snapshot are not stock changes. Compare batches
    // by ID so a refresh can return new objects in a different order.
    Map<String, PantryItem>? lastBatches;
    ref.listen(pantryListControllerProvider, (_, next) {
      final items = next.asData?.value;
      if (items == null) return;
      final previous = lastBatches;
      final current = {for (final item in items) item.id: item};
      lastBatches = current;
      if (previous == null || mapEquals(previous, current)) return;
      _pantryRevision++;
      _reviewedPreview = null;
    }, fireImmediately: true);
    return null;
  }

  void _requireSafety(int revision) {
    if (!ref.mounted ||
        revision != _safetyRevision ||
        !ref.read(safetyActionsAllowedProvider)) {
      throw StateError('Safety preferences are not confirmed');
    }
  }

  /// Review stock for the meal explicitly selected by the user.
  Future<CookingPreview> previewForDish({
    required String dishId,
    required double servings,
    MealTarget? target,
  }) async {
    final request = ++_previewRequest;
    _reviewedPreview = null;
    final revision = _safetyRevision;
    _requireSafety(revision);
    if (!isUuid(dishId)) {
      if (!ref.read(appConfigProvider).backend.isMock) {
        throw StateError('Local cooking requires the mock backend');
      }
      final profile = ref
          .read(sessionControllerProvider)
          .asData!
          .value!
          .user
          .nutritionProfile;
      if (profile.diet != DietaryPreference.balanced ||
          profile.allergies.isNotEmpty ||
          profile.healthConditions.isNotEmpty ||
          profile.dislikedIngredients.isNotEmpty) {
        throw StateError(
          'Local recipe cannot be verified against safety preferences',
        );
      }
      final preview = await _buildLocalPreview(dishId, servings, request);
      _requireSafety(revision);
      if (request != _previewRequest) {
        throw StateError('Cooking preview is stale');
      }
      _reviewedPreview = preview;
      _previewRevision = revision;
      return preview;
    }

    if (target == null) throw StateError('Choose a date and meal first');
    final itemId = await scheduleDish(
      dishId: dishId,
      servings: servings,
      target: target,
    );
    _requireSafety(revision);
    return previewForItem(itemId);
  }

  Future<MealPlan> planForDate(DateTime date) async {
    final revision = _safetyRevision;
    _requireSafety(revision);
    final result = await ref
        .read(mealPlanRepositoryProvider)
        .forWeek(MealPlan.weekStartOf(date));
    _requireSafety(revision);
    return result.valueOrThrow;
  }

  Future<String> scheduleDish({
    required String dishId,
    required double servings,
    required MealTarget target,
  }) async {
    final revision = _safetyRevision;
    _requireSafety(revision);
    final plan = await planForDate(target.date);
    final repo = ref.read(mealPlanRepositoryProvider);
    final chosenId = target.reuseItemId ?? target.replaceItemId;
    final chosen = plan.entries
        .where((entry) => entry.id == chosenId)
        .firstOrNull;
    if (chosenId != null &&
        (chosen == null ||
            chosen.status != MealPlanItemStatus.planned ||
            !chosen.isAt(target.date, target.slot))) {
      throw StateError('Selected meal has changed');
    }
    if (target.reuseItemId != null) {
      if (chosen!.dishId != dishId || chosen.servings != servings) {
        throw StateError('Selected recipe or servings have changed');
      }
      return chosen.id;
    }
    final result = target.replaceItemId != null
        ? await repo.updateEntry(
            weekStart: plan.weekStart,
            itemId: chosen!.id,
            dishId: dishId,
            servings: servings,
          )
        : await repo.addEntry(
            weekStart: plan.weekStart,
            date: target.date,
            slot: target.slot,
            dishId: dishId,
            servings: servings,
          );
    _requireSafety(revision);
    final entry = result.valueOrThrow;
    ref.invalidate(mealPlanForWeekProvider(plan.weekStart));
    ref.invalidate(shoppingListControllerProvider);
    return entry.id;
  }

  /// Review an existing scheduled dish without creating or changing a meal item.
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
    if (request != _previewRequest) {
      throw StateError('Cooking preview is stale');
    }
    _reviewedPreview = preview;
    _previewRevision = revision;
    return preview;
  }

  Future<CookingPreview> _buildLocalPreview(
    String dishId,
    double servings,
    int request,
  ) async {
    if (!servings.isFinite ||
        servings <= 0 ||
        servings != servings.truncateToDouble()) {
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
        availability.items.any(
          (item) => !item.isOptional && item.state == AvailabilityState.unknown,
        )) {
      throw StateError('Recipe availability is unknown');
    }
    final required = availability.items
        .where((item) => !item.isOptional)
        .toList();
    if (availability.items.map((item) => item.id).toSet().length !=
        availability.items.length) {
      throw StateError('Recipe ingredient identity is ambiguous');
    }
    if (required.isEmpty ||
        required.any(
          (item) =>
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
              (item.state == AvailabilityState.shortage &&
                  item.missingQuantity! <= 0) ||
              (item.state == AvailabilityState.sufficient &&
                  item.missingQuantity! != 0),
        )) {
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
      if (ingredient == null ||
          batch == null ||
          allocation.masterIngredientId == null ||
          allocation.masterIngredientId != batch.ingredientId ||
          batch.status != PantryItemStatus.active ||
          (batch.daysUntilExpiry != null && batch.daysUntilExpiry! < 0) ||
          !allocation.quantity.isFinite ||
          allocation.quantity <= 0) {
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
      covered[ingredient.id] =
          (covered[ingredient.id] ?? 0) + allocation.quantity * factor;
      deductions.add(deduction);
      expected.add({
        'recipe_ingredient_id': allocation.recipeIngredientId,
        'master_ingredient_id': allocation.masterIngredientId,
        'batch_id': allocation.batchId,
        'quantity': allocation.quantity,
        'unit': allocation.unit,
      });
    }
    if (missing.isEmpty &&
        required.any(
          (item) =>
              ((covered[item.id] ?? 0) - item.requiredQuantity!).abs() > 1e-6,
        )) {
      throw StateError('Recipe batch allocation is incomplete');
    }
    if (request != _previewRequest) {
      throw StateError('Cooking preview is stale');
    }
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
    if (_hasUnknownRequirements(preview) ||
        (preview.hasMissingIngredients && mode != CookMode.custom) ||
        (mode == CookMode.custom && consumptions == null)) {
      throw StateError('Cooking preview requires valid actual consumption');
    }
    if (mode == CookMode.all) {
      final matched = <String, ConsumptionLine>{};
      for (final deduction in preview.proposedDeductions) {
        if (deduction.recipeIngredientId.isEmpty) {
          throw StateError('Matched ingredient is unavailable');
        }
        matched.putIfAbsent(
          deduction.batchId,
          () => ConsumptionLine(
            recipeIngredientId: deduction.recipeIngredientId,
            batchId: deduction.batchId,
          ),
        );
      }
      if (matched.isEmpty) {
        throw StateError('No matched batches to consume');
      }
      consumptions = matched.values.toList();
    }
    _reviewedPreview = null;
    String sessionId;
    late CookingCompletion receipt;
    if (!isUuid(preview.recipeId)) {
      if (!ref.read(appConfigProvider).backend.isMock ||
          _localExpected == null) {
        throw StateError('Mock cooking is unavailable');
      }
      final before = ref.read(pantryListControllerProvider).asData?.value;
      if (before == null) throw StateError('Pantry is unavailable');
      final completed = await ref
          .read(cookingRepositoryProvider)
          .completeMock(
            preview,
            mode,
            _localExpected!,
            consumptions: consumptions,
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
        servings: preview.servings,
        dishName: dishName.isEmpty ? preview.recipeName : dishName,
        sessionId: 'local-${DateTime.now().millisecondsSinceEpoch}',
        changes: changes,
        updatedPantryItems: [
          for (final item in updated)
            if (item.quantity > 0) item,
        ],
        depletedItemIds: [
          for (final item in updated)
            if (item.quantity <= 0) item.id,
        ],
        nearExpiryUsedCount: changes
            .where((change) => change.nearExpiryUsed)
            .length,
        wasteAvoidedGrams: changes
            .where((change) => change.nearExpiryUsed && change.unit.isWeight)
            .fold<double>(
              0,
              (sum, change) =>
                  sum +
                  (change.before - change.after) *
                      (change.unit == MeasurementUnit.kilogram ? 1000 : 1),
            ),
      );
      ref
          .read(pantryListControllerProvider.notifier)
          .applyCookChanges(
            updated: result.updatedPantryItems,
            depletedIds: result.depletedItemIds,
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
      receipt = completeRes.valueOrThrow;
      if (receipt.sessionId != sessionId) {
        throw StateError('Cooking receipt mismatch');
      }
    }
    _requireSafety(revision);

    final result = _buildResult(
      preview: preview,
      receipt: receipt,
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

    ref.invalidate(mealPlanForWeekProvider);
    ref.invalidate(shoppingListControllerProvider);
    ref.invalidate(cookingHistoryControllerProvider);
    ref.invalidate(reportsControllerProvider);
    ref.invalidate(pantrySummaryProvider);
    state = result;
    return result;
  }

  bool _hasUnknownRequirements(CookingPreview preview) =>
      preview.scaledIngredients.isEmpty ||
      preview.scaledIngredients.any(
        (ingredient) =>
            ingredient.ingredientName.trim().isEmpty ||
            ingredient.unit == MeasurementUnit.other ||
            ingredient.quantity == null ||
            !ingredient.quantity!.isFinite ||
            ingredient.quantity! <= 0,
      ) ||
      preview.proposedDeductions.any(
        (deduction) =>
            deduction.batchId.isEmpty ||
            deduction.unit == MeasurementUnit.other ||
            !deduction.quantity.isFinite ||
            deduction.quantity <= 0,
      );

  /// Render only persisted amounts; FEFO may change between preview and completion.
  CookResult _buildResult({
    required CookingPreview preview,
    required CookingCompletion receipt,
    required String sessionId,
    required String dishName,
  }) {
    final pantryItems =
        ref.read(pantryListControllerProvider).asData?.value ?? const [];
    final byId = {for (final item in pantryItems) item.id: item};
    final changes = <PantryChange>[];
    for (final balance in receipt.balances) {
      final item = byId[balance.batchId];
      final used = receipt.consumptions
          .where((line) => line.inventoryBatchId == balance.batchId)
          .fold<double>(0, (sum, line) {
            if (line.unit != balance.unit ||
                !line.quantity.isFinite ||
                line.quantity < 0) {
              throw StateError('Invalid persisted consumption');
            }
            return sum + line.quantity;
          });
      if (used == 0) continue;
      changes.add(
        PantryChange(
          name:
              item?.name ??
              preview.scaledIngredients
                  .where(
                    (ingredient) => receipt.consumptions.any(
                      (line) =>
                          line.inventoryBatchId == balance.batchId &&
                          line.recipeIngredientId ==
                              ingredient.recipeIngredientId,
                    ),
                  )
                  .firstOrNull
                  ?.ingredientName ??
              preview.recipeName,
          unit: balance.unit,
          before: balance.quantity + used,
          after: balance.quantity,
          nearExpiryUsed: item?.isNearExpiry() ?? false,
          pantryItemId: balance.batchId,
        ),
      );
    }

    final updatedPantryItems = <PantryItem>[];
    final depletedIds = <String>[];
    for (final c in changes) {
      final item = c.pantryItemId == null ? null : byId[c.pantryItemId];
      if (item == null) continue;
      if (c.after <= 0) {
        depletedIds.add(item.id);
      } else {
        updatedPantryItems.add(item.copyWith(quantity: c.after, unit: c.unit));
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
      servings: preview.servings,
      dishName: dishName.isEmpty ? preview.recipeName : dishName,
      sessionId: sessionId,
      changes: changes,
      updatedPantryItems: updatedPantryItems,
      depletedItemIds: depletedIds,
      nearExpiryUsedCount: nearExpiryUsedCount,
      wasteAvoidedGrams: wasteAvoidedGrams,
    );
  }
}
