import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/features/personalization/presentation/screens/meal_plan_quick_generate_sheet.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage1_onboarding_flow_screen.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/domain/repositories/auth_repository.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_action_guard.dart';
import 'package:sweepfood/features/settings/presentation/screens/nutrition_profile_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/dietary_preference.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _FakeSessionController extends SessionController {
  _FakeSessionController(this._session);

  final Session _session;

  @override
  Future<Session?> build() async => _session;
}

class _SafetySync extends SafetySyncController {
  SafetyEditBase? submittedBase;
  Map<String, dynamic>? submittedPatch;
  bool reject = false;

  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;

  @override
  Future<bool> submit(SafetyEditBase? base, Map<String, dynamic> patch) async {
    submittedBase = base;
    submittedPatch = patch;
    return !reject;
  }
}

class _ConflictingSafetySync extends _SafetySync {
  final comparison = SafetySyncConflict(
    {
      'allergies': ['PEANUT'],
    },
    {'allergies': []},
  );

  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.conflict;

  @override
  SafetySyncConflict get conflict => comparison;
}

void main() {
  testWidgets(
    'profile keeps conflict review available without bypassing safety',
    (tester) async {
      const session = Session(
        accessToken: 'a',
        refreshToken: 'r',
        user: User(id: 'demo', phone: '1'),
      );
      final container = ProviderContainer(
        overrides: [
          sessionControllerProvider.overrideWith(
            () => _FakeSessionController(session),
          ),
          safetySyncControllerProvider.overrideWith(_ConflictingSafetySync.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('en'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            home: const NutritionProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(container.read(safetyActionsAllowedProvider), isFalse);
      await tester.tap(find.text('Review differences'));
      await tester.pumpAndSettle();
      expect(find.text('Use server values'), findsOneWidget);
      expect(find.text('Keep device values'), findsOneWidget);
      expect(
        container.read(safetySyncControllerProvider).asData?.value,
        SafetySyncStatus.conflict,
      );
      expect(container.read(safetyActionsAllowedProvider), isFalse);
    },
  );
  testWidgets(
    'food profile and meal-plan review follow the same saved daily targets',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      User user(int kcal) => User(
        id: 'kitchen',
        phone: '1',
        rawPreferences: {
          NutritionProfile.reviewConfirmedKey: true,
          'meal_plan_profile': {
            'completed': true,
            'targets': {'daily_kcal': kcal, 'daily_protein_g': 85},
          },
        },
      );
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(preferences),
          sessionControllerProvider.overrideWith(
            () => _FakeSessionController(
              Session(accessToken: 'a', refreshToken: 'r', user: user(2150)),
            ),
          ),
          safetySyncControllerProvider.overrideWith(_SafetySync.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('vi'),
            theme: AppTheme.light,
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            home: Scaffold(
              body: Column(
                children: [
                  MealPlanQuickGenerateSheet(onGenerateNow: () {}),
                  const Expanded(child: NutritionProfileScreen()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final l10n = AppL10n.of(
        tester.element(find.byType(MealPlanQuickGenerateSheet)),
      );
      expect(find.text(l10n.persQuickSheetKcalPerDay(2150)), findsOneWidget);
      expect(find.textContaining('2.150 kcal'), findsOneWidget);
      container
          .read(sessionControllerProvider.notifier)
          .applyUpdatedUser(user(2250));
      await tester.pumpAndSettle();
      expect(find.text(l10n.persQuickSheetKcalPerDay(2250)), findsOneWidget);
      expect(find.textContaining('2.250 kcal'), findsOneWidget);
      expect(find.text(l10n.persQuickSheetKcalPerDay(2150)), findsNothing);
      expect(find.textContaining('2.150 kcal'), findsNothing);
    },
  );
  for (final (scenario, raw, measurement, emptyText) in [
    (
      'skipped',
      <String, dynamic>{
        'personalization_v1': {'onboarding_completed_at': '2026-12-01'},
      },
      'Chưa cập nhật',
      'Chưa khai báo',
    ),
    (
      'saved defaults',
      <String, dynamic>{
        NutritionProfile.reviewConfirmedKey: true,
        'meal_plan_profile': {
          'biometrics': {'height_cm': 170, 'weight_kg': 65},
        },
      },
      '170 cm · 65 kg',
      'Không có',
    ),
    (
      'partial measurements',
      <String, dynamic>{
        'meal_plan_profile': {
          'biometrics': {'weight_kg': 64},
        },
      },
      '64 kg',
      'Chưa khai báo',
    ),
    (
      'completed',
      <String, dynamic>{
        NutritionProfile.reviewConfirmedKey: true,
        'meal_plan_profile': {'completed': true},
      },
      'Chưa cập nhật',
      'Không có',
    ),
  ]) {
    testWidgets('nutrition summary: $scenario', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final session = Session(
        accessToken: 'a',
        refreshToken: 'r',
        user: User(
          id: 'demo',
          name: 'Minh',
          phone: '+84901234567',
          rawPreferences: raw,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            safetySyncControllerProvider.overrideWith(_SafetySync.new),
            sessionControllerProvider.overrideWith(
              () => _FakeSessionController(session),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            home: const NutritionProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(measurement), findsOneWidget);
      expect(find.text(emptyText), findsAtLeastNWidgets(2));
      if (scenario == 'saved defaults')
        expect(find.text('BMI 22,5'), findsOneWidget);
      final action = switch (scenario) {
        'completed' => 'Tùy chỉnh hồ sơ',
        'saved defaults' => 'Tiếp tục thiết lập',
        _ => 'Thiết lập hồ sơ ăn uống',
      };
      expect(find.text(action), findsOneWidget);
      final notice = find.text(
        'Gợi ý tham khảo, không thay lời khuyên của bác sĩ',
      );
      if (scenario == 'completed') {
        expect(find.text('Khẩu vị của bạn'.toUpperCase()), findsOneWidget);
        expect(
          tester
              .widget<Scaffold>(
                find
                    .descendant(
                      of: find.byType(NutritionProfileScreen),
                      matching: find.byType(Scaffold),
                    )
                    .first,
              )
              .bottomNavigationBar,
          isNull,
        );
        await tester.ensureVisible(notice);
        expect(tester.takeException(), isNull);
        return;
      }
      final footerPosition = tester.getRect(notice);
      expect(
        footerPosition.top,
        greaterThan(tester.getRect(find.text(action)).bottom),
      );
      expect(footerPosition.bottom, lessThanOrEqualTo(850));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.getRect(notice), footerPosition);
      expect(find.text('Chỉnh sửa'), findsNothing);
    });
  }
  testWidgets(
    'saved summary opens prefilled setup; cancelling preserves the profile and kitchen edits stay separate',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final authRepo = _MockAuthRepository();

      const initialProfile = NutritionProfile(
        householdSize: 2,
        diet: DietaryPreference.moreVeg,
        healthConditions: [HealthCondition.hypertension],
        allergies: [AllergyGroup.shellfish],
        dislikedIngredients: [
          'rau mùi',
          'hành',
          'tỏi',
          'gừng',
          'sả',
          'ớt',
          'ngò gai',
        ],
      );
      const initialUser = User(
        id: 'u-1',
        phone: '+84901234567',
        name: 'Minh',
        dietaryPreference: DietaryPreference.moreVeg,
        nutritionProfile: initialProfile,
        rawPreferences: {
          'household_size': 2,
          'diet': 'more_veg',
          'health_conditions': ['nguoi_cao_huyet_ap'],
          'allergies': ['shellfish'],
          'disliked_ingredients': ['rau mùi'],
        },
      );

      final sync = _SafetySync();

      await tester.binding.setSurfaceSize(const Size(360, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(authRepo),
          safetySyncControllerProvider.overrideWith(() => sync),
          sessionControllerProvider.overrideWith(
            () => _FakeSessionController(
              const Session(
                user: initialUser,
                accessToken: 'a',
                refreshToken: 'r',
              ),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      await container.read(sessionControllerProvider.future);
      await container.read(safetySyncControllerProvider.future);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const NutritionProfileScreen()),
          GoRoute(
            path: Routes.settingsNutritionSetup,
            builder: (_, _) =>
                const Stage1OnboardingFlowScreen(fromProfile: true),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Disclaimer & initial values are rendered.
      expect(
        find.text('Gợi ý tham khảo, không thay lời khuyên của bác sĩ'),
        findsOneWidget,
      );
      expect(find.text('2 phần'), findsOneWidget);
      expect(find.text('rau mùi'), findsOneWidget);
      expect(find.text('+1'), findsOneWidget);
      await tester.tap(find.text('Thiết lập hồ sơ ăn uống'));
      await tester.pumpAndSettle();
      expect(find.text('Thông tin cơ bản của bạn'), findsOneWidget);
      await tester.tap(find.text('Bỏ qua'));
      await tester.pumpAndSettle();
      expect(find.text('rau mùi'), findsOneWidget);
      expect(sync.submittedPatch, isNull);
      sync.reject = true;
      await tester.tap(find.byIcon(AppIcons.add));
      await tester.pumpAndSettle();
      expect(find.text('2 phần'), findsOneWidget);
      expect(
        find.text(
          AppL10n.of(
            tester.element(find.byType(NutritionProfileScreen)),
          ).safetySyncPending,
        ),
        findsWidgets,
      );
      sync.reject = false;
      await tester.tap(find.byIcon(AppIcons.add));
      await tester.pumpAndSettle();

      expect(sync.submittedBase?.owner, 'u-1');
      expect(sync.submittedBase?.preferences['household_size'], 2);
      expect(sync.submittedPatch, {'household_size': 3});
    },
  );
}
