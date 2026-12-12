import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/mock_api_client.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/custom_usage_sheet.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/post_cook_confirm_sheet.dart';
import 'package:sweepfood/features/dishes/presentation/screens/dish_detail_screen.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_target.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

import '../../helpers/test_providers.dart';
class _HouseholdSession extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    user: User(
      id: 'household-user',
      phone: '1',
      nutritionProfile: NutritionProfile(householdSize: 3),
    ),
    accessToken: 'access',
    refreshToken: 'refresh',
  );
}
class _ConfirmedSafety extends SafetySyncController {
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
}

class _PartialCooking extends CookingController {
  @override
  Future<CookingPreview> previewForDish({
    required String dishId, required double servings, MealTarget? target,
  }) async => const CookingPreview(
    mealPlanItemId: 'partial-meal', recipeId: 'd1', recipeName: 'Món trứng',
    servings: 4,
    scaledIngredients: [
      ScaledPreviewIngredient(recipeIngredientId: 'egg', ingredientName: 'Trứng gà', quantity: 560, unit: MeasurementUnit.gram),
    ],
    proposedDeductions: [
      ProposedDeduction(recipeIngredientId: 'egg', batchId: 'b3', quantity: 220, unit: MeasurementUnit.gram),
    ],
    missingIngredients: [
      MissingIngredientPreview(recipeIngredientId: 'egg', ingredientName: 'Trứng gà', missingQuantity: 340, unit: MeasurementUnit.gram),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final client = MockApiClient(latency: Duration.zero);
  setUpAll(() async {
    // Load bundled inventory outside the widget clock.
    await client.post(ApiPaths.recipeAvailability, body: {'recipe_id': 'd1', 'servings': 2});
  });
  testWidgets('servings are visit-local and explicit values win', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    Widget app(String dishId, {int? servings}) => ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(_HouseholdSession.new),
        safetySyncControllerProvider.overrideWith(_ConfirmedSafety.new),
      ],
      child: MaterialApp(
        locale: const Locale('vi'),
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        theme: AppTheme.light,
        home: DishDetailScreen(dishId: dishId, initialServings: servings),
      ),
    );

    await tester.pumpWidget(app('d1'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('3 phần'), findsWidgets);
    await tester.tap(find.byTooltip('Tăng khẩu phần'));
    await tester.pump();
    expect(find.text('4 phần'), findsWidgets);

    await tester.pumpWidget(app('d2'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('3 phần'), findsWidgets);

    await tester.pumpWidget(app('d1', servings: 2));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('2 phần'), findsWidgets);
  });

  testWidgets(
    'DishDetailScreen cook button opens PostCookConfirmSheet (AISC Section 6.3.5)',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ...confirmedSafetyOverrides(),
            ...apiOverrides(client),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const DishDetailScreen(dishId: 'd1', initialServings: 2),
          ),
        ),
      );
      // Wait for recipe to load
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      expect(find.text('Salad bơ ức gà'), findsWidgets);
      expect(find.text('Đã nấu món này'), findsOneWidget);

      // Tap "Đã nấu món này".
      await tester.tap(find.text('Đã nấu món này'));
      await tester.pump();
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }

      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Must show PostCookConfirmSheet
      expect(find.byType(PostCookConfirmSheet), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PostCookConfirmSheet),
          matching: find.text('200 g'),
        ),
        findsOneWidget,
      );
    },
  );
  for (final theme in [AppTheme.light, AppTheme.dark]) {
    testWidgets('incomplete stock opens editable actual use in ${theme.brightness.name}', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 2000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...confirmedSafetyOverrides(), ...apiOverrides(client),
          cookingControllerProvider.overrideWith(_PartialCooking.new),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: theme,
          home: const DishDetailScreen(dishId: 'd1', initialServings: 4),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Đã nấu món này'));
      // The cook button remains busy while its modal is open.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Tiếp tục'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CustomUsageSheet), findsOneWidget);
      expect(find.textContaining('Kho chưa đủ theo công thức.'), findsOneWidget);
      expect(find.text('220 g / 220 g'), findsOneWidget);
      final slider = find.byType(Slider);
      await tester.tapAt(tester.getTopLeft(slider) + const Offset(1, 20));
      await tester.pump();
      expect(tester.widget<Slider>(slider).value, 0);
      expect(find.text('0 g / 220 g'), findsOneWidget);
      expect(find.textContaining('Không thể kiểm tra món này'), findsNothing);
    });
  }
  testWidgets('confirmation shows scaled stock quantities for five servings', (tester) async {
    const preview = CookingPreview(
      mealPlanItemId: 'meal',
      recipeId: 'recipe',
      recipeName: 'Canh gà',
      servings: 5,
      scaledIngredients: [
        ScaledPreviewIngredient(
          recipeIngredientId: 'seasoning',
          ingredientName: 'Hạt nêm',
          quantity: 5,
          unit: MeasurementUnit.gram,
          displayQuantity: 1.5,
          displayUnit: 'muỗng cà phê',
        ),
        ScaledPreviewIngredient(
          recipeIngredientId: 'herb',
          ingredientName: 'Rau ngổ',
          quantity: 19,
          unit: MeasurementUnit.gram,
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const Scaffold(body: PostCookConfirmSheet(preview: preview, dishName: 'Canh gà')),
        ),
      ),
    );
    expect(find.text('5 g'), findsOneWidget);
    expect(find.text('19 g'), findsOneWidget);
    expect(find.text('1,5 muỗng cà phê'), findsNothing);
    expect(find.textContaining('5 phần'), findsOneWidget);
    expect(find.text('Dùng một nửa'), findsNothing);
    expect(find.text('Dùng đúng định lượng'), findsOneWidget);
  });
}
