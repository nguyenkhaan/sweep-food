import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/meal_plan_proposal_sheet.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Api extends Mock implements ApiClient {}

void main() {
  testWidgets('proposal lists dishes before confirmation', (tester) async {
    final api = _Api();
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body'))).thenAnswer((_) async => {
      'status': 'FEASIBLE', 'warnings': <String>[], 'items': [
        {'recipe_id': 'r1', 'recipe_name': 'Canh rau', 'planned_for': '2026-12-07', 'meal_slot': 'LUNCH', 'servings': 2},
      ],
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [mealPlanProposalRepositoryProvider.overrideWithValue(MealPlanProposalRepository(api))],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('vi'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: MealPlanProposalSheet(planId: 'p1', weekStart: DateTime(2026, 12, 7), servings: 2)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Canh rau'), findsOneWidget);
    expect(find.text('Xác nhận thực đơn'), findsOneWidget);
    verifyNever(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body')));
  });
}
