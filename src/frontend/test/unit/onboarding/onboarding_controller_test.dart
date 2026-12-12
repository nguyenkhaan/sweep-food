import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

class _Session extends SessionController {
  _Session(this.user);
  final User user;

  @override
  Future<Session?> build() async => _session(user);

  void switchUser(User? user) =>
      state = AsyncData(user == null ? null : _session(user));

  Session _session(User user) =>
      Session(user: user, accessToken: 'test', refreshToken: 'test');
}

const _first = User(id: 'first', phone: '1');
const _second = User(id: 'second', phone: '2');
const _completePreferences = <String, dynamic>{
  NutritionProfile.reviewConfirmedKey: true,
  'meal_plan_profile': {'completed': true},
};

void main() {
  Future<ProviderContainer> setup({
    User user = _first,
    Map<String, Object> stored = const {},
  }) async {
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        sessionControllerProvider.overrideWith(() => _Session(user)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(sessionControllerProvider.future);
    container.read(onboardingControllerProvider);
    return container;
  }

  test('legacy device completion never skips a new account', () async {
    final container = await setup(stored: {AppConstants.kOnboardingDone: true});
    expect(container.read(onboardingControllerProvider), isFalse);
  });

  test(
    'completion survives signing in again but stays scoped to its account',
    () async {
      final container = await setup();
      await container.read(onboardingControllerProvider.notifier).complete();
      final prefs = container.read(sharedPreferencesProvider);
      expect(prefs.getBool('${AppConstants.kOnboardingDone}.first'), isTrue);

      final session =
          container.read(sessionControllerProvider.notifier) as _Session;
      session.switchUser(null);
      expect(container.read(onboardingControllerProvider), isFalse);
      session.switchUser(_second);
      expect(container.read(onboardingControllerProvider), isFalse);
      session.switchUser(_first);
      expect(container.read(onboardingControllerProvider), isTrue);
    },
  );

  test('a completed remote food profile skips setup on a new device', () async {
    final container = await setup(
      user: _first.copyWith(rawPreferences: _completePreferences),
    );
    expect(container.read(onboardingControllerProvider), isTrue);
  });

  test('a partial remote profile still needs onboarding', () async {
    final container = await setup(
      user: _first.copyWith(
        rawPreferences: {NutritionProfile.reviewConfirmedKey: true},
      ),
    );
    expect(container.read(onboardingControllerProvider), isFalse);
  });

  test(
    'saving answers does not dismiss the ongoing pantry introduction',
    () async {
      final container = await setup();
      final session =
          container.read(sessionControllerProvider.notifier) as _Session;
      session.switchUser(_first.copyWith(rawPreferences: _completePreferences));
      expect(container.read(onboardingControllerProvider), isFalse);
      await container.read(onboardingControllerProvider.notifier).complete();
      expect(container.read(onboardingControllerProvider), isTrue);
    },
  );
}
