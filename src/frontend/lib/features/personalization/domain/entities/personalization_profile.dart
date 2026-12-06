import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';

part 'personalization_profile.freezed.dart';

/// Stage 1 & shared taste preferences stored under `users.preferences.personalization_v1`.
@freezed
abstract class PersonalizationProfile with _$PersonalizationProfile {
  const PersonalizationProfile._();

  static const int maxCookingStyles = 3;
  static const int maxLovedIngredients = 50;

  const factory PersonalizationProfile({
    @Default(PrimaryGoal.reduceWaste) PrimaryGoal primaryGoal,
    @Default(<PainPoint>[]) List<PainPoint> painPoints,
    @Default(<CookingStyle>[]) List<CookingStyle> cookingStyles,
    @Default(<String>[]) List<String> lovedIngredients,
    DateTime? onboardingCompletedAt,
  }) = _PersonalizationProfile;

  factory PersonalizationProfile.fromPreferencesMap(Map<String, dynamic> map) {
    final raw = map['personalization_v1'];
    if (raw is! Map) return const PersonalizationProfile();
    final data = Map<String, dynamic>.from(raw);

    final goal = PrimaryGoal.fromWire(data['primary_goal']?.toString());

    final painPoints = <PainPoint>[];
    if (data['pain_points'] is List) {
      for (final item in data['pain_points'] as List) {
        final parsed = PainPoint.fromWire(item?.toString());
        if (parsed != null && !painPoints.contains(parsed)) {
          painPoints.add(parsed);
        }
      }
    }

    final styles = <CookingStyle>[];
    if (data['cooking_styles'] is List) {
      for (final item in data['cooking_styles'] as List) {
        final parsed = CookingStyle.fromWire(item?.toString());
        if (parsed != null && !styles.contains(parsed)) {
          styles.add(parsed);
          if (styles.length >= maxCookingStyles) break;
        }
      }
    }

    final loved = <String>[];
    final seen = <String>{};
    if (data['loved_ingredients'] is List) {
      for (final item in data['loved_ingredients'] as List) {
        final cleaned = item?.toString().trim() ?? '';
        if (cleaned.isEmpty) continue;
        if (seen.add(cleaned.toLowerCase())) {
          loved.add(cleaned);
          if (loved.length >= maxLovedIngredients) break;
        }
      }
    }

    DateTime? completedAt;
    final rawTs = data['onboarding_completed_at']?.toString();
    if (rawTs != null && rawTs.isNotEmpty) {
      completedAt = DateTime.tryParse(rawTs);
    }

    return PersonalizationProfile(
      primaryGoal: goal,
      painPoints: painPoints,
      cookingStyles: styles,
      lovedIngredients: loved,
      onboardingCompletedAt: completedAt,
    );
  }

  Map<String, dynamic> toPreferencesMap() => {
    'schema_version': 1,
    if (onboardingCompletedAt != null)
      'onboarding_completed_at': onboardingCompletedAt!.toUtc().toIso8601String(),
    'primary_goal': primaryGoal.wire,
    'pain_points': [for (final p in painPoints) p.wire],
    'cooking_styles': [for (final s in cookingStyles) s.wire],
    'loved_ingredients': lovedIngredients,
  };
}
