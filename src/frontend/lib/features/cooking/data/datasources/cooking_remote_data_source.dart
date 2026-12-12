import 'dart:convert';

import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/utils/idempotency.dart';
import 'package:sweepfood/features/cooking/data/models/cooked_leftover_dto.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_completion_dto.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_correction_dto.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_history_dto.dart';
import 'package:sweepfood/features/cooking/data/models/cooking_preview_dto.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooked_food.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/pantry/data/models/pantry_item_dto.dart';

/// Talks to `/cooking/*`. Throws on failure — the repository maps.
/// See `docs/api-contract.md` §6.
class CookingRemoteDataSource {
  CookingRemoteDataSource(this._api);

  final ApiClient _api;
  final Map<String, String> _completionKeys = {};
  final Map<String, String> _correctionKeys = {};

  Future<CookingCorrectionDto> correction(
    String sessionId,
    String batchId,
  ) async {
    final json = await _api.get(ApiPaths.cookingCorrection(sessionId, batchId));
    return CookingCorrectionDto(json as Map<String, dynamic>);
  }

  Future<void> correct(
    String sessionId,
    String batchId,
    double expected,
    double corrected,
  ) async {
    final body = {
      'expected_quantity': expected,
      'corrected_quantity': corrected,
    };
    final fingerprint = '$sessionId:$batchId:${jsonEncode(body)}';
    final key = _correctionKeys.putIfAbsent(fingerprint, Idempotency.newKey);
    await _api.post(
      ApiPaths.cookingCorrection(sessionId, batchId),
      body: body,
      headers: {'Idempotency-Key': key},
    );
  }

  Future<CookingPreviewResponseDto> preview(String mealPlanItemId) async {
    final json = await _api.post(
      ApiPaths.cookingPreview,
      body: {'meal_plan_item_id': mealPlanItemId},
    );
    return CookingPreviewResponseDto.fromJson(json as Map<String, dynamic>);
  }

  /// Create a planned session without deducting stock. Completion revalidates
  /// stock for automatic modes or validates each actual CUSTOM consumption.
  Future<String> createSession(String mealPlanItemId) async {
    final json = await _api.post(
      ApiPaths.cookingSessions,
      body: {'meal_plan_item_id': mealPlanItemId},
    );
    return (json as Map<String, dynamic>)['id'] as String;
  }

  Future<CookingCompletionDto> completeSession(
    String sessionId,
    CookMode mode,
    List<ConsumptionLine>? consumptions,
  ) async {
    final body = {
      'consumption_mode': mode.wire,
      if (consumptions != null)
        'consumptions': [for (final c in consumptions) c.toBody()],
    };
    // A retry of the same session and payload must replay the original receipt.
    final fingerprint = '$sessionId:${jsonEncode(body)}';
    final key = _completionKeys.putIfAbsent(fingerprint, Idempotency.newKey);
    final json = await _api.post(
      ApiPaths.cookingSessionComplete(sessionId),
      body: body,
      headers: {'Idempotency-Key': key},
    );
    return CookingCompletionDto.fromJson(json as Map<String, dynamic>);
  }

  Future<List<PantryItemDto>> completeMock(
    CookingPreview preview,
    CookMode mode,
    List<Map<String, dynamic>> expectedDeductions,
    List<ConsumptionLine>? consumptions,
  ) async {
    final json = await _api.post(
      '/mock/cooking/complete',
      body: {
        'recipe_id': preview.recipeId,
        'servings': preview.servings,
        'consumption_mode': mode.wire,
        'expected_deductions': expectedDeductions,
        if (consumptions != null)
          'consumptions': [for (final item in consumptions) item.toBody()],
      },
    );
    final batches = (json as Map<String, dynamic>)['updated_batches'] as List;
    return [
      for (final batch in batches)
        PantryItemDto.fromJson(batch as Map<String, dynamic>),
    ];
  }

  Future<CookedLeftoverDto> saveLeftover(CookedFood food) async {
    final json = await _api.post(
      ApiPaths.cookingSessionLeftovers(food.sessionId),
      body: food.toBody(),
    );
    return CookedLeftoverDto.fromJson(json as Map<String, dynamic>);
  }

  /// `GET /cooking/history` — completed sessions, newest first.
  Future<CookingHistoryListDto> history() async {
    final json = await _api.get(ApiPaths.cookingHistory);
    return CookingHistoryListDto.fromJson(json as Map<String, dynamic>);
  }

  /// `GET /cooking/history/{session_id}`.
  Future<CookingHistoryDetailDto> historyDetail(String sessionId) async {
    final json = await _api.get(ApiPaths.cookingHistoryDetail(sessionId));
    return CookingHistoryDetailDto.fromJson(json as Map<String, dynamic>);
  }
}
