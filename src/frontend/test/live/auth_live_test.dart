@Tags(['live'])
library;

/// Exercises the real auth data layer (DTO parsing + Dio + AuthInterceptor)
/// against a running backend. Skipped unless `LIVE_BASE_URL` is set, e.g.:
///
///   flutter test test/live/auth_live_test.dart \
///     --dart-define=LIVE_BASE_URL=http://localhost:4000/api
///
/// Requires an isolated loopback backend with local OTP delivery configured.
import 'package:dio/dio.dart';
import '../helpers/live_otp_capture.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/dio_api_client.dart';
import 'package:sweepfood/core/network/interceptors/auth_interceptor.dart';
import 'package:sweepfood/core/storage/secure_storage.dart';
import 'package:sweepfood/features/auth/data/datasources/auth_remote_data_source.dart';
import 'package:sweepfood/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/personalization/domain/entities/meal_plan_profile.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_enums.dart';
import 'package:sweepfood/features/personalization/domain/entities/personalization_profile.dart';

const _baseUrl = String.fromEnvironment('LIVE_BASE_URL');

/// In-memory stand-in for [SecureStore] (no platform channel in `flutter test`).
class _MemStore implements SecureStore {
  String? _access;
  String? _refresh;
  @override
  Future<String?> readAccessToken() async => _access;
  @override
  Future<String?> readRefreshToken() async => _refresh;
  @override
  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _access = accessToken;
    _refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}

void main() {
  if (_baseUrl.isEmpty) {
    test(
      'live auth (skipped: set --dart-define=LIVE_BASE_URL)',
      () {},
      skip: true,
    );
    return;
  }

  late _MemStore store;
  late DioApiClient api;
  late AuthRepositoryImpl repo;
  late LiveOtpCapture otpCapture;

  setUp(() {
    store = _MemStore();
    otpCapture = LiveOtpCapture();
    final dio = Dio(BaseOptions(baseUrl: _baseUrl))
      ..interceptors.add(otpCapture)
      ..interceptors.add(AuthInterceptor(store, baseUrl: _baseUrl));
    api = DioApiClient(dio);
    repo = AuthRepositoryImpl(AuthRemoteDataSource(api), store);
    addTearDown(dio.close);
  });

  String uniquePhone() {
    final tail = DateTime.now().microsecondsSinceEpoch.toString();
    return '+8493${tail.substring(tail.length - 8)}';
  }

  test('register -> verify+login -> me -> logout parses end to end', () async {
    final phone = uniquePhone();
    const password = 'secret12345';

    final ttl = await repo.register(
      phone: phone,
      email: registrationEmail(phone),
      password: password,
      name: 'Dart Live',
    );
    expect(ttl.fold((f) => -1, (v) => v), greaterThan(0));

    final session = await repo.verifyRegisterAndLogin(
      phone: phone,
      otp: await registrationCode(phone),
      password: password,
    );
    final s = session.fold((f) => fail('verify+login failed: $f'), (r) => r);
    expect(s.accessToken, isNotEmpty);
    expect(s.refreshToken, isNotEmpty);
    expect(s.user.phone, phone);
    expect(s.user.id, isNotEmpty);
    expect(s.user.name, 'Dart Live');
    expect(s.user.email, registrationEmail(phone));

    final me = await repo.me();
    expect(me.fold((f) => fail('me failed: $f'), (u) => u.phone), phone);

    final out = await repo.logout();
    expect(out.isRight(), isTrue);
    expect(await store.readAccessToken(), isNull);
  });

  test('login with a wrong password surfaces UnauthorizedFailure', () async {
    final phone = uniquePhone();
    const password = 'secret12345';
    await repo.register(
      phone: phone,
      email: registrationEmail(phone),
      password: password,
      name: 'Dart Live',
    );
    await repo.verifyRegisterAndLogin(
      phone: phone,
      otp: await registrationCode(phone),
      password: password,
    );

    final res = await repo.login(phone: phone, password: 'totally-wrong');
    expect(res.isLeft(), isTrue);
  });

  test('pending registration resumes and verifies with the chosen password', () async {
    final phone = uniquePhone();
    const password = 'secret12345';
    await repo.register(
      phone: phone,
      email: registrationEmail(phone),
      password: password,
      name: 'Dart Live',
    );

    final again = await repo.register(
      phone: phone,
      email: registrationEmail(phone),
      password: 'updated-password',
      name: 'dup',
    );
    expect(again.isRight(), isTrue);
    final session = await repo.verifyRegisterAndLogin(
      phone: phone,
      otp: await registrationCode(phone),
      password: 'updated-password',
    );
    expect(session.isRight(), isTrue);
  });

  Future<void> registerAndSignIn(String phone, String password) async {
    await repo.register(
      phone: phone,
      email: registrationEmail(phone),
      password: password,
      name: 'Acct Live',
    );
    final session = await repo.verifyRegisterAndLogin(
      phone: phone,
      otp: await registrationCode(phone),
      password: password,
    );
    session.fold((f) => fail('verify+login failed: $f'), (_) {});
  }

  test('updateProfile renames the account and me() reflects it', () async {
    await registerAndSignIn(uniquePhone(), 'secret12345');

    final updated = await repo.updateProfile(name: 'Renamed Live');
    expect(
      updated.fold((f) => fail('updateProfile failed: $f'), (u) => u.name),
      'Renamed Live',
    );

    final me = await repo.me();
    expect(
      me.fold((f) => fail('me failed: $f'), (u) => u.name),
      'Renamed Live',
    );
  });

  test('concurrent profile writes preserve the winner across both food flows',
      () async {
    await registerAndSignIn(uniquePhone(), 'secret12345');
    final initial = (await repo.me()).fold((f) => fail('$f'), (u) => u);
    const taste = PersonalizationProfile(
      lovedIngredients: ['Thịt bò'],
      cookingStyles: [CookingStyle.quickEasy, CookingStyle.homeRice],
    );
    const weekly = MealPlanProfile(
      completed: true,
      targets: NutritionTargets(dailyKcal: 1950, dailyProteinG: 95),
      schedule: MealPlanSchedule(plannedWeekdays: [1, 4]),
    );
    await api.patch(ApiPaths.conditionalProfile, body: {
      'expected_user_id': initial.id,
      'expected_preferences': initial.rawPreferences,
      'preferences': {
        'personalization_v1': taste.toPreferencesMap(),
        'meal_plan_profile': weekly.toPreferencesMap(),
      },
    });
    final owner = (await repo.me()).fold((f) => fail('$f'), (u) => u);
    expect(PersonalizationProfile.fromPreferencesMap(owner.rawPreferences), taste);
    expect(MealPlanProfile.fromPreferencesMap(owner.rawPreferences), weekly);
    final planner = MealPlanProposalRepository(api);
    final day = DateTime(2031, 1, 6);
    Future<int> save(String ownerId, String allergy) async {
      try {
        await api.patch(ApiPaths.conditionalProfile, body: {
          'expected_user_id': ownerId,
          'expected_preferences': owner.rawPreferences,
          'preferences': {
            'allergies': [allergy],
          },
        });
        return 200;
      } on DioException catch (e) {
        return e.response?.statusCode ?? -1;
      }
    }

    final oldProposal = (await planner.generate(
      day, 2, slots: ['DINNER'], plannedDates: [day],
    )).fold((f) => fail('$f'), (p) => p);
    expect(oldProposal.canConfirm, isTrue, reason: 'needs a seeded catalog');
    final plan = await api.post(ApiPaths.mealPlans, body: {
      'starts_on': '2031-01-06',
      'ends_on': '2031-01-12',
    }) as Map;
    final secondDay = day.add(const Duration(days: 1));
    final dinner = (await planner.generate(day, 1,
      slots: ['DINNER'], plannedDates: [secondDay],
      repeatPreference: weekly.schedule.repeatPreference.wire,
      targetDailyKcal: weekly.targets.dailyKcal,
      targetDailyProteinG: weekly.targets.dailyProteinG,
      cookingStyles: taste.cookingStyles.map((s) => s.wire).toList(),
      lovedIngredients: taste.lovedIngredients,
    )).fold((f) => fail('$f'), (p) => p);
    expect(dinner.canConfirm, isTrue);
    expect(dinner.items.every((i) => i.date == secondDay && i.servings == 1), isTrue);
    (await planner.confirm(plan['id'] as String, dinner)).fold((f) => fail('$f'), (_) {});
    final before = await api.get(ApiPaths.mealPlan(plan['id'] as String)) as Map;
    expect((before['items'] as List).map((i) => i['recipe_id']),
        unorderedEquals(dinner.items.map((i) => i.recipeId)));
    final report = await api.get(ApiPaths.reportsWasteReduction, query: {'period': 'month'}) as Map;
    expect(double.parse(report['total_saved_kg'].toString()), 0,
        reason: 'a planned meal is not food saved');
    final codes = await Future.wait([
      save(owner.id, 'peanut'),
      save(owner.id, 'egg'),
    ]);
    expect(codes, unorderedEquals([200, 409]));
    final winner = codes.first == 200 ? 'peanut' : 'egg';
    expect(await save(owner.id, winner), 200, reason: 'lost response replay');
    expect(await save('00000000-0000-4000-8000-000000000000', winner), 403);
    final persisted = (await repo.me()).fold((f) => fail('$f'), (u) => u);
    expect(persisted.rawPreferences['allergies'], [winner]);

    final ranked = await api.post(ApiPaths.recommendations, body: {
      'items': [
        {'name': 'thịt bò', 'quantity_g': 300},
      ],
    }) as Map;
    expect((ranked['request'] as Map)['allergies'], contains(winner));
    expect(ranked['items'], isEmpty);
    expect(ranked['warnings'], contains('SAFETY_VERIFICATION_UNAVAILABLE'));

    final blocked = (await planner.generate(
      day, 2, slots: ['DINNER'], plannedDates: [day],
    )).fold((f) => fail('$f'), (p) => p);
    expect(blocked.canConfirm, isFalse);
    expect(blocked.warnings, contains('NO_ACCOUNTABLE_SAFE_RECIPES'));
    expect((await planner.confirm(plan['id'] as String, oldProposal)).isLeft(),
        isTrue);
    final unchanged = await api.get(ApiPaths.mealPlan(plan['id'] as String));
    expect((unchanged as Map)['items'], before['items']);
    final itemId = (before['items'] as List).first['id'];
    await expectLater(api.post(ApiPaths.cookingPreview, body: {'meal_plan_item_id': itemId}),
        throwsA(isA<DioException>().having((e) => e.response?.statusCode, 'status', 409)));
  });

  test(
    'email change: request OTP -> verify -> me() shows the new email',
    () async {
      await registerAndSignIn(uniquePhone(), 'secret12345');
      final tail = DateTime.now().microsecondsSinceEpoch.toString();
      final email = 'live_$tail@example.com';

      final requested = await repo.requestEmailChange(email);
      expect(requested.fold((f) => -1, (ttl) => ttl), greaterThan(0));

      final confirmed = await repo.confirmEmailChange(otpCapture.takeOtp());
      expect(confirmed.isRight(), isTrue);

      final me = await repo.me();
      expect(me.fold((f) => fail('me failed: $f'), (u) => u.email), email);
    },
  );

  test(
    'phone change: request OTP -> confirm -> me() shows the new phone',
    () async {
      await registerAndSignIn(uniquePhone(), 'secret12345');
      final newPhone = uniquePhone();

      final requested = await repo.requestPhoneChange(newPhone);
      expect(requested.fold((f) => -1, (ttl) => ttl), greaterThan(0));

      final confirmed = await repo.confirmPhoneChange(otpCapture.takeOtp());
      expect(confirmed.isRight(), isTrue);

      final me = await repo.me();
      expect(me.fold((f) => fail('me failed: $f'), (u) => u.phone), newPhone);
    },
  );

  test('password reset: request OTP -> verify -> sign in with new password', () async {
    final phone = uniquePhone();
    await registerAndSignIn(phone, 'secret12345');

    final requested = await repo.requestPasswordReset(phone);
    expect(requested.fold((f) => -1, (ttl) => ttl), greaterThan(0));
    final confirmed = await repo.confirmPasswordReset(
      phone: phone,
      otp: otpCapture.takeOtp(),
      newPassword: 'resetpassword12345',
    );
    expect(confirmed.isRight(), isTrue);
    final again = await repo.login(phone: phone, password: 'resetpassword12345');
    expect(again.isRight(), isTrue);
  });

  test(
    'password change: request OTP -> verify -> sign in with new password',
    () async {
      final phone = uniquePhone();
      await registerAndSignIn(phone, 'secret12345');

      final requested = await repo.requestPasswordChange();
      expect(requested.fold((f) => -1, (ttl) => ttl), greaterThan(0));

      final confirmed = await repo.confirmPasswordChange(
        phone: phone,
        otp: otpCapture.takeOtp(),
        newPassword: 'brandnew12345',
      );
      expect(confirmed.isRight(), isTrue);

      // Sessions are revoked server-side; the new password must work.
      final again = await repo.login(phone: phone, password: 'brandnew12345');
      expect(again.isRight(), isTrue);
    },
  );

  test('activeSessions() lists the session created by signing in', () async {
    final phone = uniquePhone();
    await registerAndSignIn(phone, 'secret12345');

    final res = await repo.activeSessions();
    final list = res.fold((f) => fail('activeSessions failed: $f'), (r) => r);

    expect(list, isNotEmpty);
    expect(list.every((s) => s.id.isNotEmpty), isTrue);
    // expires_at is always in the future for an active session.
    expect(list.first.expiresAt.isAfter(DateTime.now()), isTrue);
  });

  test('revokeSession() drops a session from the list', () async {
    final phone = uniquePhone();
    const password = 'secret12345';
    await registerAndSignIn(phone, password);
    // A second sign-in => a second server session to revoke.
    final second = await repo.login(phone: phone, password: password);
    second.fold((f) => fail('second login failed: $f'), (_) {});

    final before = (await repo.activeSessions()).fold(
      (f) => fail('list failed: $f'),
      (r) => r,
    );
    expect(before.length, greaterThanOrEqualTo(2));

    final revoke = await repo.revokeSession(before.last.id);
    expect(revoke.isRight(), isTrue);

    final after = (await repo.activeSessions()).fold(
      (f) => fail('list failed: $f'),
      (r) => r,
    );
    expect(after.any((s) => s.id == before.last.id), isFalse);
    expect(after.length, before.length - 1);
  });

  test('revokeSession() with an unknown id surfaces a Failure', () async {
    await registerAndSignIn(uniquePhone(), 'secret12345');

    final res = await repo.revokeSession(
      '00000000-0000-4000-8000-000000000000',
    );
    expect(res.isLeft(), isTrue);
  });
}
