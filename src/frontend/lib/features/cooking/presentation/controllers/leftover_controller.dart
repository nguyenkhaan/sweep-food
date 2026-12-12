import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/data/repositories/cooking_repository_impl.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooked_food.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_history_controller.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';

part 'leftover_controller.g.dart';

/// D-06 — saves leftover portions as a refrigerated batch and refreshes the
/// pantry list. Kept alive: the saving sheet only `read`s this.
@Riverpod(keepAlive: true)
class LeftoverController extends _$LeftoverController {
  @override
  FutureOr<void> build() {}

  Future<void> save(CookedFood food) async {
    if (state.isLoading) throw StateError('Save in progress');
    final owner = ref.read(sessionControllerProvider).asData?.value?.user.id;
    if (owner == null) throw StateError('Authentication required');
    state = const AsyncLoading();
    final res = await ref.read(cookingRepositoryProvider).saveLeftover(food);
    if (!ref.mounted) throw StateError('Session ended');
    if (ref.read(sessionControllerProvider).asData?.value?.user.id != owner) {
      state = const AsyncData(null);
      throw StateError('Account changed');
    }
    res.fold(
      (f) {
        state = AsyncError(f, StackTrace.current);
        throw f;
      },
      (item) {
        ref.invalidate(pantryListControllerProvider);
        ref.invalidate(pantrySummaryProvider);
        ref.invalidate(cookingHistoryDetailProvider(food.sessionId));
        state = const AsyncData(null);
      },
    );
  }
}
