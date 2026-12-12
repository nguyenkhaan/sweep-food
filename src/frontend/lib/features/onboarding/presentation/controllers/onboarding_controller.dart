import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sweepfood/core/analytics/analytics_events.dart';
import 'package:sweepfood/core/analytics/analytics_provider.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

part 'onboarding_controller.g.dart';

/// Whether this account has finished (or skipped) onboarding. A device-wide
/// legacy flag must never suppress setup for another account on the same phone.
@Riverpod(keepAlive: true)
class OnboardingController extends _$OnboardingController {
  String? _userId;

  String _key(String userId) => '${AppConstants.kOnboardingDone}.$userId';

  @override
  bool build() {
    _userId = ref.watch(
      sessionControllerProvider.select(
        (session) => session.asData?.value?.user.id,
      ),
    );
    if (_userId == null) return false;
    final locallyDone =
        ref.watch(sharedPreferencesProvider).getBool(_key(_userId!)) ?? false;
    // Read the saved profile when entering the account, so existing profiles
    // work across devices. Do not finish the tour in the middle of saving its
    // questions: the optional pantry introduction still follows that save.
    final preferences = ref
        .read(sessionControllerProvider)
        .asData!
        .value!
        .user
        .rawPreferences;
    return locallyDone ||
        FoodSetupProgress.fromPreferences(preferences) ==
            FoodSetupProgress.complete;
  }

  Future<void> complete() async {
    final userId = _userId;
    if (userId == null) return;
    await ref.read(sharedPreferencesProvider).setBool(_key(userId), true);
    if (!ref.mounted || _userId != userId) return;
    state = true;
    ref.read(analyticsProvider).log(AnalyticsEvents.onboardingCompleted);
  }

  /// Only for tests / "đăng xuất rồi vào lại" flows that want the tour again.
  Future<void> reset() async {
    final userId = _userId;
    if (userId == null) return;
    await ref.read(sharedPreferencesProvider).remove(_key(userId));
    if (!ref.mounted || _userId != userId) return;
    state = false;
  }
}

/// The persisted diet mode chosen at onboarding (A-05) and synced with
/// `users.preferences.diet` via `PATCH /users/profile`.
@Riverpod(keepAlive: true)
class DietaryPreferenceController extends _$DietaryPreferenceController {
  SafetyEditBase? _base;
  @override
  DietaryPreference? build() {
    _base = ref.read(safetySyncControllerProvider.notifier).captureBase();
    final userDiet = ref
        .watch(sessionControllerProvider)
        .asData
        ?.value
        ?.user
        .nutritionProfile
        .diet;
    final raw = ref
        .watch(sharedPreferencesProvider)
        .getString(AppConstants.kDietaryPreference);
    if (userDiet != null) return userDiet;
    return raw == null ? null : DietaryPreference.fromWire(raw);
  }

  /// Updates local storage and optionally syncs `diet` to `PATCH /users/profile`.
  Future<void> set(
    DietaryPreference? preference, {
    bool syncRemote = true,
  }) async {
    if (!syncRemote) return;
    if (preference == null) return;
    final saved = await ref.read(safetySyncControllerProvider.notifier).submit(
      _base,
      {'diet': preference.wire},
    );
    if (!saved) return;
    if (!ref.mounted) return;
    _base = ref.read(safetySyncControllerProvider.notifier).captureBase();
    state = preference;
    ref
        .read(analyticsProvider)
        .setUserProperty(AnalyticsUserProps.dietaryPreference, preference.wire);
    await ref
        .read(sharedPreferencesProvider)
        .setString(AppConstants.kDietaryPreference, preference.wire);
  }
}
