import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart' show Right;
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/cooking/data/repositories/cooking_repository_impl.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_completion.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/domain/repositories/cooking_repository.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/post_cook_confirm_sheet.dart';
import 'package:sweepfood/features/dishes/domain/entities/cooking_step.dart';
import 'package:sweepfood/features/dishes/domain/entities/local_dishes.dart';
import 'package:sweepfood/features/dishes/presentation/controllers/dish_detail_controller.dart';
import 'package:sweepfood/features/dishes/presentation/screens/dish_detail_screen.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/screens/home_screen.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/meal_plan/domain/repositories/meal_plan_repository.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

import '../../helpers/test_providers.dart';

class _Meals extends Mock implements MealPlanRepository {}

class _Cooking extends Mock implements CookingRepository {}

void main() {
  testWidgets(
    'cancel then cook the second serving of a repeated dinner recipe',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(500, 1150));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const recipeId = '12345678-1234-1234-1234-123456789abc';
      const name = 'Đậu phộng kho quẹt chay';
      final day = DateTime(2026, 12, 13);
      final first = MealPlanEntry(
        id: 'first',
        dishId: recipeId,
        dishName: name,
        date: day,
        slot: MealSlot.dinner,
        servings: 4,
      );
      var second = first.copyWith(id: 'second', servings: 2.5);
      final week = MealPlan.weekStartOf(day);
      final meals = _Meals();
      final cooking = _Cooking();
      when(() => meals.forWeek(week)).thenAnswer(
        (_) async => Right(
          MealPlan(id: 'plan', weekStart: week, entries: [first, second]),
        ),
      );
      when(() => cooking.preview('second')).thenAnswer(
        (_) async => const Right(
          CookingPreview(
            mealPlanItemId: 'second',
            recipeId: recipeId,
            recipeName: name,
            servings: 2.5,
            scaledIngredients: [
              ScaledPreviewIngredient(
                recipeIngredientId: 'peanut',
                ingredientName: 'Đậu phộng',
                quantity: 80,
                unit: MeasurementUnit.gram,
              ),
            ],
          ),
        ),
      );
      when(
        () => cooking.createSession('second'),
      ).thenAnswer((_) async => const Right('receipt'));
      when(
        () => cooking.complete('receipt', CookMode.exact, consumptions: null),
      ).thenAnswer((_) async {
        second = second.copyWith(status: MealPlanItemStatus.completed);
        return const Right(
          CookingCompletion(
            sessionId: 'receipt',
            consumptions: [],
            balances: [],
          ),
        );
      });
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '${Routes.suggestions}/dish/:id',
            builder: (_, state) => DishDetailScreen(
              dishId: state.pathParameters['id']!,
              mealPlanItemId: state.uri.queryParameters['mealPlanItemId'],
            ),
          ),
          GoRoute(
            path: Routes.cookResult,
            builder: (_, _) => const Scaffold(body: Text('Receipt')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...confirmedSafetyOverrides(),
            mealClockProvider.overrideWithValue(
              () => DateTime.utc(2026, 12, 13, 14),
            ),
            mealPlanRepositoryProvider.overrideWithValue(meals),
            cookingRepositoryProvider.overrideWithValue(cooking),
            homeDashboardProvider.overrideWith(
              (_) async => const HomeDashboardData(
                nearExpiryItems: [],
                suggestions: AsyncData([]),
              ),
            ),
            dishByIdProvider(recipeId).overrideWith(
              (_) async => getLocalDish('d1').copyWith(
                id: recipeId,
                name: name,
                steps: const [CookingStep(order: 1, text: 'Kho đậu phộng')],
              ),
            ),
            recipeAvailabilityProvider((
              recipeId,
              2.5,
            )).overrideWith((_) async => null),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light,
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('4 phần · Chưa nấu'), findsOneWidget);
      await tester.tap(find.text('2,5 phần · Chưa nấu'));
      await tester.pumpAndSettle();
      expect(find.text('Tối · 13/12 · 2,5 phần'), findsOneWidget);
      await tester.tap(find.text('Đã nấu món này'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PostCookConfirmSheet), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      verifyNever(() => cooking.createSession(any()));
      expect(find.text('Đã nấu món này'), findsOneWidget);
      await tester.tap(find.text('Từng bước'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hoàn tất và Trừ kho'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dùng đúng định lượng'));
      await tester.pumpAndSettle();
      expect(find.text('Receipt'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('Đã nấu món này'), findsNothing);
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('2,5 phần · Đã nấu'), findsOneWidget);
      expect(find.text('4 phần · Chưa nấu'), findsOneWidget);
      verify(() => cooking.createSession('second')).called(1);
      verifyNever(() => cooking.createSession('first'));
    },
  );
}
