import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/data/repositories/cooking_repository_impl.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_correction.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_history.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/reports/presentation/controllers/reports_controller.dart';
import 'package:sweepfood/features/shopping_list/presentation/controllers/shopping_list_controller.dart';

part 'cooking_history_controller.g.dart';

/// D-08 — the completed-cooking-session list (`GET /cooking/history`).
@riverpod
class CookingHistoryController extends _$CookingHistoryController {
  @override
  Future<List<CookingHistoryEntry>> build() async {
    final res = await ref.watch(cookingRepositoryProvider).history();
    return res.valueOrThrow;
  }

  Future<void> refresh() async {
    ref.invalidateSelf();
    await future;
  }

  Future<CookingCorrection> correction(String sessionId, String batchId) async {
    final keepAlive = ref.keepAlive();
    try {
      final owner = ref.read(sessionControllerProvider).asData?.value?.user.id;
      if (owner == null) throw StateError('Authentication required');
      final result = await ref
          .read(cookingRepositoryProvider)
          .correction(sessionId, batchId);
      if (!ref.mounted ||
          ref.read(sessionControllerProvider).asData?.value?.user.id != owner) {
        throw StateError('Session changed');
      }
      return result.valueOrThrow;
    } finally {
      keepAlive.close();
    }
  }

  Future<void> correct(
    String sessionId,
    String batchId,
    double expected,
    double corrected,
  ) async {
    final keepAlive = ref.keepAlive();
    try {
      final owner = ref.read(sessionControllerProvider).asData?.value?.user.id;
      if (owner == null) throw StateError('Authentication required');
      final result = await ref
          .read(cookingRepositoryProvider)
          .correct(sessionId, batchId, expected, corrected);
      if (!ref.mounted ||
          ref.read(sessionControllerProvider).asData?.value?.user.id != owner) {
        throw StateError('Session changed');
      }
      result.valueOrThrow;
      ref.invalidate(cookingHistoryDetailProvider(sessionId));
      ref.invalidate(pantryListControllerProvider);
      ref.invalidate(reportsControllerProvider);
      ref.invalidate(homeSavingsProvider);
      ref.invalidate(homeDashboardProvider);
      ref.invalidate(shoppingListControllerProvider);
    } finally {
      keepAlive.close();
    }
  }
}

/// One completed session in full (`GET /cooking/history/{id}`).
@riverpod
Future<CookingHistoryDetail> cookingHistoryDetail(
  Ref ref,
  String sessionId,
) async {
  final res = await ref
      .watch(cookingRepositoryProvider)
      .historyDetail(sessionId);
  return res.valueOrThrow;
}
