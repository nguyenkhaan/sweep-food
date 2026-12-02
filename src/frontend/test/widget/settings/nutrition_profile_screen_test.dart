import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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

  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;

  @override
  Future<bool> submit(SafetyEditBase? base, Map<String, dynamic> patch) async {
    submittedBase = base;
    submittedPatch = patch;
    return true;
  }
}


void main() {
  testWidgets(
    'NutritionProfileScreen submits a conditional safety edit (dark theme)',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final authRepo = _MockAuthRepository();

      const initialProfile = NutritionProfile(
        householdSize: 2,
        diet: DietaryPreference.moreVeg,
        healthConditions: [HealthCondition.hypertension],
        allergies: [AllergyGroup.shellfish],
        dislikedIngredients: ['rau mùi'],
      );
      const initialUser = User(
        id: 'u-1',
        phone: '+84901234567',
        name: 'Minh',
        dietaryPreference: DietaryPreference.moreVeg,
        nutritionProfile: initialProfile,
      );

      final sync = _SafetySync();

      await tester.binding.setSurfaceSize(const Size(430, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final container = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authRepositoryProvider.overrideWithValue(authRepo),
        safetySyncControllerProvider.overrideWith(() => sync),
        sessionControllerProvider.overrideWith(
          () => _FakeSessionController(const Session(
            user: initialUser, accessToken: 'a', refreshToken: 'r',
          )),
        ),
      ]);
      addTearDown(container.dispose);
      await container.read(sessionControllerProvider.future);
      await container.read(safetySyncControllerProvider.future);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const NutritionProfileScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Disclaimer & initial values are rendered.
      expect(
        find.text('Gợi ý tham khảo, không thay lời khuyên của bác sĩ'),
        findsOneWidget,
      );
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Ăn chay'), findsOneWidget);

      // Increment household size to 3 and pick Vegetarian.
      await tester.tap(find.byIcon(AppIcons.add).first);
      await tester.pumpAndSettle();
      expect(find.text('3'), findsOneWidget);

      await tester.tap(find.text('Ăn chay'));
      await tester.pumpAndSettle();

      // Scroll down to toggle a health condition, allergy, and add a disliked item.
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Tiểu đường'),
        300,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Tiểu đường'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Đậu phộng'),
        300,
        scrollable: scrollable,
      );
      await tester.tap(find.text('Đậu phộng'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('rau mùi'),
        300,
        scrollable: scrollable,
      );
      expect(find.text('rau mùi'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Hành tây');
      await tester.tap(find.text('Thêm'));
      await tester.pumpAndSettle();
      expect(find.text('Hành tây'), findsOneWidget);

      // Save profile via sticky bottom CTA.
      await tester.tap(find.text('Lưu hồ sơ ăn uống'));
      await tester.pumpAndSettle();

      expect(sync.submittedBase?.owner, 'u-1');
      expect(sync.submittedBase?.preferences, isEmpty);
      expect(sync.submittedPatch, {
        'household_size': 3,
        'diet': 'vegetarian',
        'health_conditions': ['nguoi_cao_huyet_ap', 'nguoi_tieu_duong'],
        'allergies': ['shellfish', 'peanut'],
        'disliked_ingredients': ['rau mùi', 'Hành tây'],
      });
    },
  );
}
