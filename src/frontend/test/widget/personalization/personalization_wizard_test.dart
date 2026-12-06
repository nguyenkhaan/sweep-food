import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage1_onboarding_flow_screen.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage2_meal_plan_wizard_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

Widget _wrap(Widget child, {ThemeData? theme, bool disableAnimations = false, double textScale = 1.0}) {
  return MaterialApp(
    theme: theme ?? AppTheme.light,
    localizationsDelegates: AppL10n.localizationsDelegates,
    supportedLocales: AppL10n.supportedLocales,
    locale: const Locale('vi'),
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

  testWidgets('Stage 2 starts at Activity, supports shortcut and Reduced Motion', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: _wrap(
          const Stage2MealPlanWizardScreen(),
          disableAnimations: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mức độ vận động của bạn?'), findsOneWidget);

    await tester.tap(find.text('Tôi đã biết chỉ số calo & đạm của mình'));
    await tester.pumpAndSettle();
    expect(find.text('Mục tiêu mỗi ngày của bạn'), findsOneWidget);
  });
}
