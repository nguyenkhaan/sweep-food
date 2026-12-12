import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooked_food.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_completion.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_correction.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_history.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';

abstract interface class CookingRepository {
  Future<Result<CookingCorrection>> correction(
    String sessionId,
    String batchId,
  );
  Future<Result<void>> correct(
    String sessionId,
    String batchId,
    double expected,
    double corrected,
  );

  /// `POST /cooking/preview` — read-only, writes nothing.
  Future<Result<CookingPreview>> preview(String mealPlanItemId);

  /// `POST /cooking/sessions` — creates a `PLANNED` session.
  Future<Result<String>> createSession(String mealPlanItemId);

  /// `POST /cooking/sessions/{id}/complete` — deducts stock.
  Future<Result<CookingCompletion>> complete(
    String sessionId,
    CookMode mode, {
    List<ConsumptionLine>? consumptions,
  });

  /// Mock-only atomic completion, conditional on the reviewed allocations.
  Future<Result<List<PantryItem>>> completeMock(
    CookingPreview preview,
    CookMode mode,
    List<Map<String, dynamic>> expectedDeductions, {
    List<ConsumptionLine>? consumptions,
  });

  /// Save leftover portions as a new `COOKED_FOOD` batch
  /// (`POST /cooking/sessions/{id}/leftovers`).
  Future<Result<PantryItem>> saveLeftover(CookedFood food);

  /// `GET /cooking/history` — completed sessions, newest first.
  Future<Result<List<CookingHistoryEntry>>> history();

  /// `GET /cooking/history/{sessionId}` — one completed session in full.
  Future<Result<CookingHistoryDetail>> historyDetail(String sessionId);
}
