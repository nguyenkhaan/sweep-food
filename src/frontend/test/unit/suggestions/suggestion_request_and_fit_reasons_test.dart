import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/features/suggestions/data/models/recommendation_dto.dart';
import 'package:sweepfood/features/suggestions/domain/entities/suggestion_request.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';

void main() {
  test('parses every cooking adaptation from the recommendation', () {
    final dto = RecommendationItemDto.fromJson({
      'recipe_id': 'r1',
      'recipe_name': 'Canh',
      'adaptations': [
        {
          'restriction': 'nguoi_soi_than',
          'action': 'REDUCE',
          'ingredient_name': 'bột ngọt',
          'suggested_display': 'Dùng ít bột ngọt.',
          'suggested_display_en': 'Use less MSG.',
        },
        {
          'restriction': 'nguoi_soi_than',
          'action': 'REDUCE',
          'ingredient_name': 'hạt nêm',
          'suggested_display': 'Dùng ít hạt nêm.',
          'suggested_display_en': 'Use less seasoning.',
        },
      ],
    });
    expect(dto.adaptations.map((a) => a.ingredientName), ['bột ngọt', 'hạt nêm']);
    expect(dto.adaptations.first.action, 'reduce');
    expect(dto.adaptations.last.guidanceVi, 'Dùng ít hạt nêm.');
  });

  test('parses legacy cooking adaptation fields and personalization tier', () {
    final dto = RecommendationItemDto.fromJson({
      'recipe_id': 'r2',
      'recipe_name': 'Canh',
      'personalization_tier': 'ADAPTABLE',
      'adaptations': [
        {
          'condition': 'nguoi_soi_than',
          'action': 'reduce',
          'ingredient_name': 'muối',
          'guidance_vi': 'Nêm nhạt hơn.',
          'guidance_en': 'Use less salt.',
        },
      ],
    });

    expect(dto.personalizationTier, 'ADAPTABLE');
    expect(dto.adaptations.single.condition, 'nguoi_soi_than');
    expect(dto.adaptations.single.guidanceEn, 'Use less salt.');
  });

  test('recommendation uses scaled nutrition instead of recipe defaults', () {
    final dto = RecommendationItemDto.fromJson({
      'recipe_id': 'r1',
      'recipe_name': 'Dish',
      'servings': 2,
      'calories_per_serving': 120,
      'protein_g': 30,
      'carbs_g': 20,
      'fat_g': 10,
      'recipe_summary': {
        'id': 'r1',
        'name': 'Dish',
        'default_servings': 4,
        'nutrition': {
          'calories': 1000,
          'protein_g': 100,
          'carbs_g': 80,
          'fat_g': 40,
        },
      },
    });
    final nutrition = dto.dish!.toEntity().nutritionPerServing;
    expect(nutrition.isAvailable, isTrue);
    expect(nutrition.energyKcal, 120);
    expect(nutrition.proteinG, 15);
  });

  test('unknown scaled nutrition does not fall back to recipe totals', () {
    final dto = RecommendationItemDto.fromJson({
      'recipe_id': 'r1',
      'servings': 2,
      'calories_per_serving': null,
      'recipe_summary': {
        'id': 'r1',
        'name': 'Dish',
        'default_servings': 4,
        'nutrition': {
          'calories': 1000,
          'protein_g': 100,
          'carbs_g': 80,
          'fat_g': 40,
        },
      },
    });
    expect(dto.dish!.toEntity().nutritionPerServing.isAvailable, isFalse);
  });

  group('SuggestionRequest.toBody', () {
    test(
      'never maps moreVeg to vegetarian and delegates profile to backend',
      () {
        const request = SuggestionRequest(
          pantryItems: [
            RecommendationPantryItemDraft(
              name: 'Cải thìa',
              code: '4001',
              quantityG: 250,
              hoursToExpire: 24,
            ),
          ],
          dietaryPreference: DietaryPreference.moreVeg,
          mealType: MealType.dinner,
          householdSize: 2,
        );

        final body = request.toBody();

        expect(body.keys, equals(['items']));
        expect(body['dietary_restrictions'], isNull);
        expect(body['scenario_type'], isNull);
        expect(body['allergies'], isNull);
        expect(body['disliked_ingredients'], isNull);
        expect((body['items'] as List).length, 1);
      },
    );
  });

  group('RecommendationItemDto fit_reasons parsing', () {
    test('extracts trimmed non-empty fit_reasons from recommendation JSON', () {
      final dto = RecommendationItemDto.fromJson({
        'recipe_id': 'r-1',
        'recipe_name': 'Đậu phụ sốt cà chua',
        'rank': 1,
        'rank_score': 2.5,
        'fit_reasons': [
          ' Ít muối, hợp người cao huyết áp ',
          '',
          '≈ 320 kcal/suất · 18 g đạm',
          'Không có hải sản có vỏ',
        ],
      });

      expect(dto.fitReasons, [
        'Ít muối, hợp người cao huyết áp',
        '≈ 320 kcal/suất · 18 g đạm',
        'Không có hải sản có vỏ',
      ]);
    });

    test('defaults fitReasons to empty list when omitted', () {
      final dto = RecommendationItemDto.fromJson({
        'recipe_id': 'r-2',
        'recipe_name': 'Canh rau cải',
        'rank': 2,
      });

      expect(dto.fitReasons, isEmpty);
    });
  });
}
