import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';
import 'package:sweepfood/features/reports/data/models/report_dto.dart';

class _MockApi extends Mock implements ApiClient {}

void main() {
  test('report preserves server mass rather than inventing counts', () {
    final report = WasteReductionSummaryDto.fromJson({
      'period': 'month',
      'total_saved_kg': '1.234',
      'weekly_series': ['0.234'],
      'weekly_labels': ['2026-12-07'],
      'top_saved_ingredients': [
        {'name': 'Cà rốt', 'saved_kg': '0.123'},
      ],
    }).toEntity();
    expect(report.wasteAvoidedKg, 1.234);
    expect(report.weeklyBars.single.value, 234);
    expect(report.byCategory.single.count, 123);
    expect(report.itemsUsedBeforeExpiry, 0);
    expect(report.dishesCooked, 0);
  });

  test('proposal sends selected scheduling and nutrition parameters', () async {
    final api = _MockApi();
    final repository = MealPlanProposalRepository(api);
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body')))
        .thenAnswer((_) async => {'status': 'INFEASIBLE', 'items': [], 'warnings': []});
    await repository.generate(
      DateTime(2026, 12, 7), 1,
      slots: ['LUNCH', 'SNACK'],
      plannedDates: [DateTime(2026, 12, 8)],
      repeatPreference: 'batch_heavy',
      targetDailyKcal: 1800,
      targetDailyProteinG: 100,
      cookingStyles: ['quick_easy'],
      lovedIngredients: ['Cà rốt'],
      breakfastSelfManaged: true,
      lunchStyle: 'cold_quick',
    );
    final body = verify(() => api.post(
      ApiPaths.mealPlanProposals, body: captureAny(named: 'body'),
    )).captured.single as Map;
    expect(body['slots'], ['LUNCH', 'SNACK']);
    expect(body['planned_dates'], ['2026-12-08']);
    expect(body['repeat_preference'], 'batch_heavy');
    expect(body['target_daily_kcal'], 1800);
    expect(body['target_daily_protein_g'], 100);
    expect(body['cooking_styles'], ['quick_easy']);
    expect(body['loved_ingredients'], ['Cà rốt']);
    expect(body['breakfast_self_managed'], isTrue);
    expect(body['lunch_style'], 'cold_quick');
  });

  test('proposal remains read-only until explicitly confirmed', () async {
    final api = _MockApi();
    final repository = MealPlanProposalRepository(api);
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body'))).thenAnswer((_) async => {
      'status': 'FEASIBLE',
      'warnings': <String>[],
      'items': [
        {'recipe_id': 'r1', 'recipe_name': 'Canh rau', 'media_url': 'https://example.org/dish.jpg', 'planned_for': '2026-12-07', 'meal_slot': 'LUNCH', 'servings': 2},
      ],
    });
    when(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body'))).thenAnswer((_) async => {});

    final proposal = (await repository.generate(DateTime(2026, 12, 7), 2)).valueOrThrow;
    expect(proposal.canConfirm, isTrue);
    expect(proposal.items.single.slot, MealSlot.lunch);
    expect(proposal.items.single.imageUrl, 'https://example.org/dish.jpg');
    expect(proposal.items.single.toJson(), isNot(contains('media_url')));
    verifyNever(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body')));
    (await repository.confirm('p1', proposal)).valueOrThrow;
    final body = verify(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: captureAny(named: 'body'))).captured.single as Map;
    expect((body['items'] as List).single['recipe_id'], 'r1');
    expect((body['items'] as List).single['planned_for'], '2026-12-07');
  });
}
