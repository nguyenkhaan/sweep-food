import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

final mealClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Redraw open meal planners only when availability changes or the app resumes.
final mealWindowProvider = Provider.autoDispose<DateTime>((ref) {
  final now = ref.watch(mealClockProvider)();
  final today = vietnamMealDate(now);
  final next = MealSlot.values
      .map((slot) => mealSlotDeadline(today, slot))
      .firstWhere((deadline) => deadline.isAfter(now));
  final timer = Timer(next.difference(now), ref.invalidateSelf);
  final lifecycle = AppLifecycleListener(onResume: ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  ref.onDispose(lifecycle.dispose);
  return now;
});
