import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/meal_plan/domain/entities/meal_plan_entry.dart';

/// User-configurable local clock times for Breakfast / Lunch / Dinner / Snack.
/// Persisted in [SharedPreferences] with sensible defaults so every user can
/// adapt their daily schedule without requiring a backend schema change.
class MealSlotTimesController extends Notifier<Map<MealSlot, TimeOfDay?>> {
  static const Map<MealSlot, TimeOfDay?> defaults = {
    MealSlot.breakfast: TimeOfDay(hour: 7, minute: 0),
    MealSlot.lunch: TimeOfDay(hour: 12, minute: 0),
    MealSlot.dinner: TimeOfDay(hour: 18, minute: 30),
    MealSlot.snack: null,
  };

  static String _keyFor(MealSlot slot) => 'meal_slot_time_${slot.name}';

  static String formatTime(TimeOfDay time) {
    final hh = time.hour.toString().padLeft(2, '0');
    final mm = time.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static TimeOfDay? _parseTime(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    final parts = raw.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  SharedPreferences? _tryPrefs() {
    try {
      return ref.read(sharedPreferencesProvider);
    } on Object {
      return null;
    }
  }

  @override
  Map<MealSlot, TimeOfDay?> build() {
    final prefs = _tryPrefs();
    return {
      for (final slot in MealSlot.values)
        slot: prefs != null && prefs.containsKey(_keyFor(slot))
            ? _parseTime(prefs.getString(_keyFor(slot)))
            : defaults[slot],
    };
  }

  Future<void> setTime(MealSlot slot, TimeOfDay? time) async {
    state = {...state, slot: time};
    final prefs = _tryPrefs();
    if (prefs == null) return;
    if (time == null) {
      await prefs.setString(_keyFor(slot), '');
    } else {
      await prefs.setString(_keyFor(slot), formatTime(time));
    }
  }

  Future<void> resetDefaults() async {
    state = Map<MealSlot, TimeOfDay?>.of(defaults);
    final prefs = _tryPrefs();
    if (prefs == null) return;
    for (final slot in MealSlot.values) {
      await prefs.remove(_keyFor(slot));
    }
  }
}

final mealSlotTimesProvider =
    NotifierProvider<MealSlotTimesController, Map<MealSlot, TimeOfDay?>>(
      MealSlotTimesController.new,
    );
