import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

class _MockApi extends Mock implements ApiClient {}

void main() {
  test('proposal remains read-only until explicitly confirmed', () async {
    final api = _MockApi();
    final repository = MealPlanProposalRepository(api);
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body'))).thenAnswer((_) async => {
      'status': 'FEASIBLE',
      'warnings': <String>[],
      'items': [
        {'recipe_id': 'r1', 'recipe_name': 'Canh rau', 'planned_for': '2026-12-07', 'meal_slot': 'LUNCH', 'servings': 2},
      ],
    });
    when(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body'))).thenAnswer((_) async => {});

    final proposal = (await repository.generate(DateTime(2026, 12, 7), 2)).valueOrThrow;
    expect(proposal.canConfirm, isTrue);
    expect(proposal.items.single.slot, MealSlot.lunch);
    verifyNever(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body')));
    (await repository.confirm('p1', proposal)).valueOrThrow;
    final body = verify(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: captureAny(named: 'body'))).captured.single as Map;
    expect((body['items'] as List).single['recipe_id'], 'r1');
    expect((body['items'] as List).single['planned_for'], '2026-12-07');
  });
}
