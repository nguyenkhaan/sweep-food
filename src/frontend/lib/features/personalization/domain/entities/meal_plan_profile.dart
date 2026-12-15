import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';

part 'meal_plan_profile.freezed.dart';

@freezed
abstract class BiometricsProfile with _$BiometricsProfile {
  const BiometricsProfile._();

  static const int minAge = 14;
  static const int maxAge = 85;
  static const int minHeightCm = 130;
  static const int maxHeightCm = 210;
  static const int minWeightKg = 35;
  static const int maxWeightKg = 150;

  const factory BiometricsProfile({
    @Default(BiologicalSex.male) BiologicalSex sex,
    @Default(25) int age,
    @Default(168) int heightCm,
    @Default(62) int weightKg,
    @Default(ActivityLevel.lightlyActive) ActivityLevel activityLevel,
  }) = _BiometricsProfile;

  factory BiometricsProfile.fromMap(Map<String, dynamic> map) {
    final age = (map['age'] as num?)?.toInt() ?? 25;
    final height = (map['height_cm'] as num?)?.toInt() ?? 168;
    final weight = (map['weight_kg'] as num?)?.toInt() ?? 62;
    return BiometricsProfile(
      sex: BiologicalSex.fromWire(map['sex']?.toString()),
      age: age.clamp(minAge, maxAge),
      heightCm: height.clamp(minHeightCm, maxHeightCm),
      weightKg: weight.clamp(minWeightKg, maxWeightKg),
      activityLevel: ActivityLevel.fromWire(map['activity_level']?.toString()),
    );
  }

  Map<String, dynamic> toMap() => {
    'sex': sex.wire,
    'age': age.clamp(minAge, maxAge),
    'height_cm': heightCm.clamp(minHeightCm, maxHeightCm),
    'weight_kg': weightKg.clamp(minWeightKg, maxWeightKg),
    'activity_level': activityLevel.wire,
  };
}

@freezed
abstract class NutritionTargets with _$NutritionTargets {
  const NutritionTargets._();

  static const int minDailyKcal = 1000;
  static const int maxDailyKcal = 4500;
  static const int minDailyProteinG = 40;
  static const int maxDailyProteinG = 250;

  const factory NutritionTargets({
    @Default(1850) int dailyKcal,
    @Default(110) int dailyProteinG,
    @Default(false) bool isCustomOverride,
  }) = _NutritionTargets;

  factory NutritionTargets.fromMap(Map<String, dynamic> map) {
    final kcal = (map['daily_kcal'] as num?)?.toInt() ?? 1850;
    final protein = (map['daily_protein_g'] as num?)?.toInt() ?? 110;
    return NutritionTargets(
      dailyKcal: kcal.clamp(minDailyKcal, maxDailyKcal),
      dailyProteinG: protein.clamp(minDailyProteinG, maxDailyProteinG),
      isCustomOverride: map['is_custom_override'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
    'daily_kcal': dailyKcal.clamp(minDailyKcal, maxDailyKcal),
    'daily_protein_g': dailyProteinG.clamp(minDailyProteinG, maxDailyProteinG),
    'is_custom_override': isCustomOverride,
  };
}

@freezed
abstract class MealPlanSchedule with _$MealPlanSchedule {
  const MealPlanSchedule._();

  const factory MealPlanSchedule({
    @Default(<String>['LUNCH', 'DINNER']) List<String> mealSlots,
    @Default(BreakfastOffReason.skip) BreakfastOffReason breakfastOffReason,
    @Default(LunchStyle.warm) LunchStyle lunchStyle,
    @Default(false) bool includeMorningSnack,
    @Default(false) bool includeAfternoonSnack,
    @Default(<int>[1, 2, 3, 4, 5, 6, 7]) List<int> plannedWeekdays,
    @Default(<String, List<String>>{}) Map<String, List<String>> skippedSlotsByWeekday,
    @Default(RepeatPreference.balanced) RepeatPreference repeatPreference,
    @Default(1) int startOffsetDays,
  }) = _MealPlanSchedule;

  bool get hasBreakfast => mealSlots.contains('BREAKFAST');
  bool get hasLunch => mealSlots.contains('LUNCH');
  bool get hasDinner => mealSlots.contains('DINNER');
  bool get hasAnySnack => includeMorningSnack || includeAfternoonSnack;

  int get activeMainSlotCount =>
      mealSlots.where((s) => s == 'BREAKFAST' || s == 'LUNCH' || s == 'DINNER').length;

  bool includes(int weekday, String slot) => plannedWeekdays.contains(weekday) &&
      (slot == 'SNACK' ? hasAnySnack : mealSlots.contains(slot)) &&
      !(skippedSlotsByWeekday['$weekday']?.contains(slot) ?? false);

  int get scheduledWeekdayCount =>
      plannedWeekdays.where((day) => effectiveApiSlots.any((slot) => includes(day, slot))).length;

  int get totalPlannedMeals => plannedWeekdays.fold(0, (n, day) =>
      n + mealSlots.where((slot) => includes(day, slot)).length);

  List<String> get effectiveApiSlots {
    final list = <String>[
      for (final s in const ['BREAKFAST', 'LUNCH', 'DINNER'])
        if (mealSlots.contains(s)) s,
      if (hasAnySnack) 'SNACK',
    ];
    return list.isEmpty ? const ['LUNCH', 'DINNER'] : list;
  }

  factory MealPlanSchedule.fromMap(Map<String, dynamic> map) {
    final slots = <String>[];
    if (map['meal_slots'] is List) {
      for (final item in map['meal_slots'] as List) {
        final s = item?.toString().toUpperCase() ?? '';
        if (s == 'BREAKFAST' || s == 'LUNCH' || s == 'DINNER') {
          if (!slots.contains(s)) slots.add(s);
        }
      }
    }
    final weekdays = <int>[];
    if (map['planned_weekdays'] is List) {
      for (final item in map['planned_weekdays'] as List) {
        final d = (item as num?)?.toInt();
        if (d != null && d >= 1 && d <= 7 && !weekdays.contains(d)) {
          weekdays.add(d);
        }
      }
    }
    weekdays.sort();
    final offset = (map['start_offset_days'] as num?)?.toInt() ?? 1;

    return MealPlanSchedule(
      mealSlots: slots.isEmpty ? const ['LUNCH', 'DINNER'] : slots,
      breakfastOffReason: BreakfastOffReason.fromWire(
        map['breakfast_off_reason']?.toString(),
      ),
      lunchStyle: LunchStyle.fromWire(map['lunch_style']?.toString()),
      includeMorningSnack: map['include_morning_snack'] == true,
      includeAfternoonSnack: map['include_afternoon_snack'] == true,
      plannedWeekdays: weekdays.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : weekdays,
      skippedSlotsByWeekday: {
        if (map['skipped_slots_by_weekday'] case final Map skipped)
          for (final entry in skipped.entries)
            if (entry.value is List) entry.key.toString(): List<String>.from((entry.value as List).whereType<String>()),
      },
      repeatPreference: RepeatPreference.fromWire(
        map['repeat_preference']?.toString(),
      ),
      startOffsetDays: offset.clamp(0, 6),
    );
  }

  Map<String, dynamic> toMap() => {
    'meal_slots': mealSlots,
    'breakfast_off_reason': breakfastOffReason.wire,
    'lunch_style': lunchStyle.wire,
    'include_morning_snack': includeMorningSnack,
    'include_afternoon_snack': includeAfternoonSnack,
    'planned_weekdays': plannedWeekdays,
    'skipped_slots_by_weekday': skippedSlotsByWeekday,
    'repeat_preference': repeatPreference.wire,
    'start_offset_days': startOffsetDays.clamp(0, 6),
  };
}

/// Stage 2 solo meal-plan setup stored under `users.preferences.meal_plan_profile`.
@freezed
abstract class MealPlanProfile with _$MealPlanProfile {
  const MealPlanProfile._();

  const factory MealPlanProfile({
    @Default(false) bool completed,
    DateTime? completedAt,
    @Default('solo') String mode,
    @Default(BiometricsProfile()) BiometricsProfile biometrics,
    @Default(NutritionTargets()) NutritionTargets targets,
    @Default(MealPlanSchedule()) MealPlanSchedule schedule,
  }) = _MealPlanProfile;
  bool allows(DateTime date, String slot) => !completed || schedule.includes(date.weekday, slot);

  factory MealPlanProfile.fromPreferencesMap(Map<String, dynamic> map) {
    final raw = map['meal_plan_profile'];
    if (raw is! Map) return const MealPlanProfile();
    final data = Map<String, dynamic>.from(raw);

    DateTime? completedAt;
    final rawTs = data['completed_at']?.toString();
    if (rawTs != null && rawTs.isNotEmpty) {
      completedAt = DateTime.tryParse(rawTs);
    }

    return MealPlanProfile(
      completed: data['completed'] == true,
      completedAt: completedAt,
      mode: data['mode']?.toString() ?? 'solo',
      biometrics: data['biometrics'] is Map
          ? BiometricsProfile.fromMap(
              Map<String, dynamic>.from(data['biometrics'] as Map),
            )
          : const BiometricsProfile(),
      targets: data['targets'] is Map
          ? NutritionTargets.fromMap(
              Map<String, dynamic>.from(data['targets'] as Map),
            )
          : const NutritionTargets(),
      schedule: data['schedule'] is Map
          ? MealPlanSchedule.fromMap(
              Map<String, dynamic>.from(data['schedule'] as Map),
            )
          : const MealPlanSchedule(),
    );
  }

  Map<String, dynamic> toPreferencesMap() => {
    'schema_version': 1,
    'completed': completed,
    if (completedAt != null) 'completed_at': completedAt!.toUtc().toIso8601String(),
    'mode': mode,
    'biometrics': biometrics.toMap(),
    'targets': targets.toMap(),
    'schedule': schedule.toMap(),
  };
}
