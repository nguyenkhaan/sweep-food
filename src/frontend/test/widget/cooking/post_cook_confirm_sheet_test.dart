import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_confirmation.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooking_preview.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/cooking_controller.dart';
import 'package:sweepfood/features/cooking/presentation/widgets/post_cook_confirm_sheet.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _Pantry extends PantryListController {
  @override
  Future<List<PantryItem>> build() async => [PantryItem(
    id: 'batch', name: 'Chicken', category: '', quantity: 250,
    unit: MeasurementUnit.gram, storageTier: StorageTier.fridge,
    addedAt: DateTime(2026), source: PantrySource.manual,
    status: PantryItemStatus.active,
  )];
}
class _Cooking extends CookingController {
  int calls = 0;
  @override
  CookResult? build() => null;
  @override
  Future<CookResult> confirm({required CookingPreview preview, required CookMode mode,
    required String dishName, List<ConsumptionLine>? consumptions}) async {
    calls++;
    throw StateError('Simulated request failure');
  }
}
const _preview = CookingPreview(mealPlanItemId: 'meal', recipeId: 'recipe',
  recipeName: 'Dish', servings: 1,
  scaledIngredients: [ScaledPreviewIngredient(recipeIngredientId: 'ingredient',
    ingredientName: 'Chicken', quantity: 100, unit: MeasurementUnit.gram)],
  proposedDeductions: [ProposedDeduction(recipeIngredientId: 'ingredient',
    batchId: 'batch', quantity: 100, unit: MeasurementUnit.gram)]);

void main() => registerPostCookTests();

void registerPostCookTests({bool simulateScreen = true}) {
  testWidgets('use all needs explicit approval; cancellation and failure preserve the flow', (tester) async {
    if (simulateScreen) {
      await tester.binding.setSurfaceSize(const Size(430, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
    }
    final cooking = _Cooking();
    final container = ProviderContainer(overrides: [
      pantryListControllerProvider.overrideWith(_Pantry.new),
      cookingControllerProvider.overrideWith(() => cooking),
    ]);
    addTearDown(container.dispose);
    final subscription = container.listen(pantryListControllerProvider, (_, __) {});
    addTearDown(subscription.close);
    await container.read(pantryListControllerProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: MaterialApp(
      theme: AppTheme.light, locale: const Locale('en'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () => PostCookConfirmSheet.show(context, preview: _preview, dishName: 'Dish'),
        child: const Text('Open'),
      ))),
    )));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final l10n = AppL10n.of(tester.element(find.byType(PostCookConfirmSheet)));
    await tester.tap(find.text(l10n.cookModeAll));
    await tester.pumpAndSettle();
    expect(find.text(l10n.cookAllReviewTitle), findsOneWidget);
    expect(find.text('Chicken: 250 g'), findsOneWidget);
    expect(cooking.calls, 0);
    await tester.tap(find.text(l10n.commonCancel));
    await tester.pumpAndSettle();
    expect(cooking.calls, 0);
    expect(find.byType(PostCookConfirmSheet), findsOneWidget);
    await tester.tap(find.text(l10n.cookModeAll));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.commonConfirm));
    await tester.pumpAndSettle();
    expect(cooking.calls, 1);
    expect(find.text(l10n.cookReviewAgain), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text(l10n.cookModeAll));
    await tester.pumpAndSettle();
    expect(cooking.calls, 1);
    expect(container.read(pantryListControllerProvider).requireValue.single.quantity, 250);
    await tester.tap(find.text(l10n.commonClose));
    await tester.pumpAndSettle();
    expect(find.byType(PostCookConfirmSheet), findsNothing);
  });
}
