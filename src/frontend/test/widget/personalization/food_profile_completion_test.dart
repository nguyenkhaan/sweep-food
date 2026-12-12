import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/stage1_onboarding_controller.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage1_onboarding_flow_screen.dart';
import 'package:sweepfood/features/personalization/presentation/widgets/food_profile_completion_view.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _SavingWizard extends Stage1OnboardingController {
  final result = Completer<bool>();

  @override
  Stage1OnboardingState build() => const Stage1OnboardingState(step: 8);

  @override
  Future<bool> submit({bool skipped = false}) async {
    state = state.copyWith(isSaving: true);
    try {
      return await result.future;
    } finally {
      if (ref.mounted) state = state.copyWith(isSaving: false);
    }
  }
}

void main() {
  final haptics = <Object?>[];
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    haptics.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments);
          }
          return null;
        });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> openSaveStep(WidgetTester tester, _SavingWizard wizard) async {
    final prefs = await SharedPreferences.getInstance();
    final router = GoRouter(
      initialLocation: '/setup',
      routes: [
        GoRoute(
          path: '/setup',
          builder: (_, _) => const Stage1OnboardingFlowScreen(),
        ),
        GoRoute(
          path: Routes.onboardingPantry,
          builder: (_, _) => const Scaffold(body: Text('pantry setup')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          stage1OnboardingControllerProvider.overrideWith(() => wizard),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'completion waits for a successful save and continues to pantry once',
    (tester) async {
      final wizard = _SavingWizard();
      await openSaveStep(tester, wizard);
      await tester.tap(find.text('Lưu hồ sơ ăn uống'));
      await tester.pump();
      expect(find.byType(FoodProfileCompletionView), findsNothing);
      wizard.result.complete(true);
      await tester.pumpAndSettle();
      expect(find.text('Hồ sơ ăn uống đã sẵn sàng'), findsOneWidget);
      expect(find.text('pantry setup'), findsNothing);
      expect(
        haptics.where((h) => h == 'HapticFeedbackType.mediumImpact'),
        hasLength(1),
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(FoodProfileCompletionView), findsOneWidget);
      await tester.tap(find.text('Xong'));
      await tester.pumpAndSettle();
      expect(find.text('pantry setup'), findsOneWidget);
      expect(find.byType(FoodProfileCompletionView), findsNothing);
    },
  );

  for (final failsWithException in [false, true]) {
    testWidgets(
      'save failure ($failsWithException) stays on the form without a celebration',
      (tester) async {
        final wizard = _SavingWizard();
        await openSaveStep(tester, wizard);
        await tester.tap(find.text('Lưu hồ sơ ăn uống'));
        await tester.pump();
        if (failsWithException) {
          wizard.result.completeError(StateError('save failed'));
        } else {
          wizard.result.complete(false);
        }
        await tester.pumpAndSettle();
        expect(find.byType(FoodProfileCompletionView), findsNothing);
        expect(find.text('Lưu hồ sơ ăn uống'), findsOneWidget);
        expect(
          haptics.where((h) => h == 'HapticFeedbackType.mediumImpact'),
          isEmpty,
        );
      },
    );
  }

  testWidgets('skip goes directly to pantry without a completion', (
    tester,
  ) async {
    await openSaveStep(tester, _SavingWizard());
    await tester.tap(find.text('Bỏ qua'));
    await tester.pumpAndSettle();
    expect(find.text('pantry setup'), findsOneWidget);
    expect(find.byType(FoodProfileCompletionView), findsNothing);
    expect(
      haptics.where((h) => h == 'HapticFeedbackType.mediumImpact'),
      isEmpty,
    );
  });

  for (final reduced in [false, true]) {
    testWidgets('completion supports large text and reduced motion=$reduced', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(568, 320);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var continued = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: reduced ? AppTheme.dark : AppTheme.light,
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: MediaQuery(
            data: MediaQueryData(
              disableAnimations: reduced,
              textScaler: const TextScaler.linear(1.8),
            ),
            child: FoodProfileCompletionView(onContinue: () => continued++),
          ),
        ),
      );
      await tester.pump();
      if (!reduced) {
        expect(
          haptics.where((h) => h == 'HapticFeedbackType.mediumImpact'),
          isEmpty,
        );
      }
      await tester.pumpAndSettle();
      expect(
        haptics.where((h) => h == 'HapticFeedbackType.mediumImpact'),
        hasLength(1),
      );
      await tester.tap(find.text('Xong'));
      await tester.pump();
      await tester.tap(find.text('Xong'));
      await tester.pump();
      expect(continued, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('leaving during animation disposes its ticker', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: FoodProfileCompletionView(onContinue: () {}),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(
      haptics.where((h) => h == 'HapticFeedbackType.mediumImpact'),
      isEmpty,
    );
  });
}
