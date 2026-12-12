import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/network/api_result.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/cooking/data/datasources/cooking_remote_data_source.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooked_food.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_completion.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_correction.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_history.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/domain/repositories/cooking_repository.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';

part 'cooking_repository_impl.g.dart';

@Riverpod(keepAlive: true)
CookingRepository cookingRepository(Ref ref) => CookingRepositoryImpl(
  CookingRemoteDataSource(ref.watch(apiClientProvider)),
);

class CookingRepositoryImpl implements CookingRepository {
  CookingRepositoryImpl(this._remote);

  final CookingRemoteDataSource _remote;

  @override
  Future<Result<CookingCorrection>> correction(
    String sessionId,
    String batchId,
  ) => runGuarded(
    () async => (await _remote.correction(sessionId, batchId)).toEntity(),
  );

  @override
  Future<Result<void>> correct(
    String sessionId,
    String batchId,
    double expected,
    double corrected,
  ) => runGuarded(
    () => _remote.correct(sessionId, batchId, expected, corrected),
  );

  @override
  Future<Result<CookingPreview>> preview(String mealPlanItemId) => runGuarded(
    () async =>
        (await _remote.preview(mealPlanItemId)).toEntity(mealPlanItemId),
  );

  @override
  Future<Result<String>> createSession(String mealPlanItemId) =>
      runGuarded(() => _remote.createSession(mealPlanItemId));

  @override
  Future<Result<CookingCompletion>> complete(
    String sessionId,
    CookMode mode, {
    List<ConsumptionLine>? consumptions,
  }) => runGuarded(
    () async => (await _remote.completeSession(
      sessionId,
      mode,
      consumptions,
    )).toEntity(),
  );

  @override
  Future<Result<List<PantryItem>>> completeMock(
    CookingPreview preview,
    CookMode mode,
    List<Map<String, dynamic>> expectedDeductions, {
    List<ConsumptionLine>? consumptions,
  }) => runGuarded(
    () async => [
      for (final item in await _remote.completeMock(
        preview,
        mode,
        expectedDeductions,
        consumptions,
      ))
        item.toEntity(),
    ],
  );

  @override
  Future<Result<PantryItem>> saveLeftover(CookedFood food) => runGuarded(
    () async => (await _remote.saveLeftover(food)).toEntity(food.dishName),
  );

  @override
  Future<Result<List<CookingHistoryEntry>>> history() => runGuarded(
    () async =>
        (await _remote.history()).items.map((e) => e.toEntity()).toList(),
  );

  @override
  Future<Result<CookingHistoryDetail>> historyDetail(String sessionId) =>
      runGuarded(
        () async => (await _remote.historyDetail(sessionId)).toEntity(),
      );
}
