import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/shopping_plan_sheet.dart';
import 'package:sweepfood/features/shopping_list/data/repositories/shopping_list_repository_impl.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_list.dart';
import 'package:sweepfood/features/shopping_list/domain/entities/shopping_plan_preview.dart';
import 'package:sweepfood/features/shopping_list/domain/repositories/shopping_list_repository.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Repository extends Fake implements ShoppingListRepository {
  List<ShoppingMealSelection>? previewScope;
  List<ShoppingMealSelection>? savedScope;
  int writes = 0;
  int previews = 0;
  bool failNextPreview = false;
  @override
  Future<Result<ShoppingList?>> current() async => const Right(null);
  @override
  Future<Result<List<ShoppingPreviewLine>>> preview({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
  }) async {
    previews++;
    if (failNextPreview) {
      failNextPreview = false;
      return const Left(NetworkFailure());
    }
    previewScope = scope;
    return const Right([
      ShoppingPreviewLine(
        name: 'Cà chua',
        requiredQuantity: 100,
        availableQuantity: 20,
        coveredByCart: 10,
        missingQuantity: 70,
        unit: 'GRAM',
      ),
    ]);
  }

  @override
  Future<Result<ShoppingList>> generate({
    required String mealPlanId,
    List<ShoppingMealSelection>? scope,
    bool updateScope = false,
  }) async {
    expect(updateScope, isTrue);
    savedScope = scope;
    writes++;
    return const Right(ShoppingList(id: 'cart'));
  }
}

void main() {
  testWidgets('preview precedes update and keeps the chosen meal scope', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(375, 812));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _Repository()..failNextPreview = true;
    final monday = DateTime(2026, 1, 5);
    final plan = MealPlan(
      id: 'plan',
      weekStart: monday,
      entries: [
        MealPlanEntry(id: 'expired', date: monday, slot: MealSlot.breakfast, dishId: '3', servings: 1),
        MealPlanEntry(
          id: 'a',
          date: monday,
          slot: MealSlot.lunch,
          dishId: '1',
          servings: 1,
        ),
        MealPlanEntry(
          id: 'b',
          date: monday,
          slot: MealSlot.dinner,
          dishId: '2',
          servings: 1,
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mealClockProvider.overrideWithValue(() => DateTime.utc(2026, 1, 5, 5)),
          shoppingListRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          home: Scaffold(body: ShoppingPlanSheet(plan: plan)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sáng'), findsNothing);
    await tester.tap(find.text('Xem trước'));
    await tester.pumpAndSettle();
    expect(repository.previews, 1);
    expect(find.text('Không có kết nối mạng. Kiểm tra lại và thử lại.'), findsOneWidget);
    await tester.tap(find.text('Xem trước'));
    await tester.pumpAndSettle();
    expect(repository.previews, 2);
    expect(repository.previewScope, isNull);
    expect(repository.writes, 0);
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem trước'));
    await tester.pumpAndSettle();
    expect(repository.writes, 0);
    expect(repository.previewScope!.single.slot, MealSlot.lunch);
    expect(find.text('Cà chua'), findsOneWidget);
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    expect(find.text('Xem trước'), findsOneWidget);
    expect(find.text('Cập nhật danh sách'), findsNothing);
    await tester.tap(find.text('Tối'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem trước'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cập nhật danh sách'));
    await tester.pumpAndSettle();
    expect(repository.writes, 1);
    expect(repository.savedScope!.single.slot, MealSlot.lunch);
    expect(tester.takeException(), isNull);
  });
}
