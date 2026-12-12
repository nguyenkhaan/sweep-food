import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage1_onboarding_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage2_meal_plan_wizard_controller.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage1_onboarding_flow_screen.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/ingredient_chip_cloud.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _SyncedWizard extends Stage1OnboardingController {
  @override
  Stage1OnboardingState build() => const Stage1OnboardingState();

  @override
  Future<bool> submit({bool skipped = false}) async => true;
}

Widget _wrap(Widget child, {ThemeData? theme, bool disableAnimations = false, double textScale = 1.0, Locale locale = const Locale('vi')}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: locale,
    home: MediaQuery(
      data: MediaQueryData(
        disableAnimations: disableAnimations,
        textScaler: TextScaler.linear(textScale),
      ),
      child: child,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Stage 1 renders 4 steps (Biometrics -> Diet/Health -> Allergies) in Dark + 1.3x scale', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: _wrap(
          const Stage1OnboardingFlowScreen(),
          theme: AppTheme.dark,
          textScale: 1.3,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Thông tin cơ bản của bạn'), findsOneWidget);

    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Chiều cao & Cân nặng'), findsOneWidget);

    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn có theo chế độ ăn hay kiêng khem gì không?'), findsOneWidget);

    await tester.tap(find.text('Tiếp tục'));
    await tester.pumpAndSettle();
    expect(find.text('Bạn có dị ứng thực phẩm nào không?'), findsOneWidget);
  });

  testWidgets('profile basics and diet choices use the selected English locale', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: _wrap(const Stage1OnboardingFlowScreen(), locale: const Locale('en')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Your basic info'), findsOneWidget);
    expect(find.text('Male'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Height & Weight'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Any diet or restrictions?'), findsOneWidget);
    expect(find.text('Balanced diet'), findsOneWidget);
  });

  testWidgets('localized quick ingredient preserves the canonical avoided value', (tester) async {
    final selected = <String>[];
    var displayLabel = 'Scallion';
    late StateSetter refresh;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                refresh = setState;
                return IngredientChipCloud(
                  title: 'Avoid',
                  subtitle: 'Avoided ingredients',
                  hintText: 'Search',
                  selectedItems: selected,
                  quickSuggestions: [
                    QuickIngredientSuggestion('Hành lá', 'ing_onion', displayLabel: displayLabel),
                  ],
                  onAdd: (value) => setState(() => selected.add(value)),
                  onRemove: (value) => setState(() => selected.remove(value)),
                );
              },
            ),
          ),
        ),
      ),
    );
    final chip = find.widgetWithText(OutlinedButton, 'Scallion');
    final initialBounds = tester.getRect(chip);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(selected, ['Hành lá']);
    expect(find.text('Scallion'), findsOneWidget);
    expect(tester.getRect(chip), initialBounds);
    expect(find.descendant(of: chip, matching: find.byIcon(AppIcons.check)), findsOneWidget);
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(selected, isEmpty);
    await tester.tap(chip);
    await tester.pumpAndSettle();

    refresh(() => displayLabel = 'Hành lá');
    await tester.pumpAndSettle();
    expect(selected, ['Hành lá']);
    expect(find.text('Hành lá'), findsOneWidget);

    refresh(() {
      selected.clear();
      displayLabel = 'Scallion';
    });
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  ScAlLiOn  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(selected, ['Hành lá']);
    expect(find.text('Scallion'), findsOneWidget);
  });

  testWidgets('profile setup can be skipped, reopened and saved to the same tab', (tester) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (context, _) => Scaffold(body: TextButton(
        onPressed: () => context.push('/setup'), child: const Text('Thiết lập ngay'),
      ))),
      GoRoute(path: '/setup', builder: (_, _) => const Stage1OnboardingFlowScreen(fromProfile: true)),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [stage1OnboardingControllerProvider.overrideWith(_SyncedWizard.new)],
      child: MaterialApp.router(
        routerConfig: router, theme: AppTheme.light, locale: const Locale('vi'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
      ),
    ));
    await tester.tap(find.text('Thiết lập ngay'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thiết lập ngay'));
    await tester.pumpAndSettle();
    for (var step = 1; step < 9; step++) {
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
      if (step == 5) {
        for (final (unit, amount) in [('g đạm / ngày', '92'), ('kcal / ngày', '2180')]) {
          await tester.tap(find.text(unit));
          await tester.pumpAndSettle();
          final input = find.byType(TextFormField);
          await tester.enterText(input, '0');
          await tester.pump();
          expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Áp dụng')).onPressed, isNull);
          await tester.enterText(input, amount);
          await tester.pump();
          await tester.tap(find.text('Áp dụng'));
          await tester.pumpAndSettle();
        }
        expect(find.text('92'), findsOneWidget);
        expect(find.text('2180'), findsOneWidget);
      }
    }
    await tester.tap(find.text('Lưu hồ sơ ăn uống'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ ăn uống đã sẵn sàng'), findsOneWidget);
    await tester.tap(find.text('Xong'));
    await tester.pumpAndSettle();
    expect(find.text('Thiết lập ngay'), findsOneWidget);
  });

  testWidgets('schedule explains minimum selections and the date sheet updates the schedule', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: _wrap(const Stage1OnboardingFlowScreen(), theme: AppTheme.dark, textScale: 1.5),
    ));
    await tester.pumpAndSettle();
    for (var step = 0; step < 7; step++) {
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(find.text('Bữa trưa'), 150, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Bữa trưa'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Bữa tối'), 150, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Bữa tối'));
    await tester.pumpAndSettle();
    expect(container.read(stage2MealPlanWizardControllerProvider).schedule.mealSlots, ['DINNER']);
    final wizardScroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Cần giữ ít nhất 1 bữa chính.'), 150, scrollable: wizardScroll);
    expect(find.text('Cần giữ ít nhất 1 bữa chính.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('CN'), 200, scrollable: wizardScroll);
    for (final label in ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }
    expect(container.read(stage2MealPlanWizardControllerProvider).schedule.plannedWeekdays, [7]);
    expect(find.text('Cần giữ ít nhất 1 ngày.'), findsOneWidget);
    await tester.scrollUntilVisible(find.byIcon(AppIcons.calendar), 200, scrollable: wizardScroll);
    await tester.tap(find.byIcon(AppIcons.calendar));
    await tester.pumpAndSettle();
    final today = find.byType(RadioListTile<int>).first;
    await tester.ensureVisible(today);
    await tester.tap(today);
    await tester.pumpAndSettle();
    expect(container.read(stage2MealPlanWizardControllerProvider).schedule.startOffsetDays, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('R12: Diet & Health step shows flexible vegetarian description and kidney stone tile', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: const Stage1OnboardingFlowScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Advance to Diet & Health step.
    for (var i = 0; i < 5 && find.text('Ăn chay').evaluate().isEmpty; i++) {
      await tester.tap(find.text('Tiếp tục'));
      await tester.pumpAndSettle();
    }
    await tester.drag(find.byType(ListView).first, const Offset(0, -150));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ăn chay'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.textContaining('Ăn chay linh hoạt'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Người sỏi thận'), findsOneWidget);
    await tester.tap(find.text('Người sỏi thận'), warnIfMissed: false);
    await tester.pumpAndSettle();
  });
}
