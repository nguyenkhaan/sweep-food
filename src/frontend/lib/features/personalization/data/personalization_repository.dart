import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';

final personalizationRepositoryProvider = Provider<PersonalizationRepository>(
  (ref) => PersonalizationRepository(ref.watch(sharedPreferencesProvider)),
);

class PersonalizationCacheBundle {
  const PersonalizationCacheBundle({
    required this.personalization,
    required this.mealPlan,
  });

  final PersonalizationProfile personalization;
  final MealPlanProfile mealPlan;
}

class PersonalizationRepository {
  const PersonalizationRepository(this._prefs);
  final SharedPreferences _prefs;

  String _keyFor(String userId) => '${AppConstants.kPersonalizationCache}.$userId';

  PersonalizationCacheBundle? readCache(String userId) {
    final raw = _prefs.getString(_keyFor(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      return PersonalizationCacheBundle(
        personalization: PersonalizationProfile.fromPreferencesMap(map),
        mealPlan: MealPlanProfile.fromPreferencesMap(map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> writeCache(
    String userId, {
    required PersonalizationProfile personalization,
    required MealPlanProfile mealPlan,
  }) async {
    final payload = {
      'personalization_v1': personalization.toPreferencesMap(),
      'meal_plan_profile': mealPlan.toPreferencesMap(),
    };
    await _prefs.setString(_keyFor(userId), jsonEncode(payload));
  }

  Future<void> clearCache(String userId) async {
    await _prefs.remove(_keyFor(userId));
  }
}
