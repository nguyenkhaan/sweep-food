import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';

class _Session extends SessionController {
  _Session(this.allergic);
  final bool allergic;

  @override
  Future<Session?> build() async => Session(
    user: User(
      id: 'u',
      phone: '1',
      nutritionProfile: NutritionProfile(
        allergies: allergic ? [AllergyGroup.sesame] : [],
      ),
    ),
    accessToken: 'test',
    refreshToken: 'test',
  );
}

Future<void> _openBanner(
  WidgetTester tester, {
  bool allergic = false,
  List<String> warnings = const [],
  ThemeData? theme,
  double textScale = 1,
  bool reduceMotion = false,
  Locale locale = const Locale('vi'),
}) async {
  final container = ProviderContainer(
    overrides: [
      sessionControllerProvider.overrideWith(() => _Session(allergic)),
    ],
  );
  addTearDown(container.dispose);
  await container.read(sessionControllerProvider.future);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: theme ?? AppTheme.light,
        locale: locale,
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: reduceMotion,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: AllergyWarningBanner(warnings: warnings),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final (allergic, warnings, title) in [
    (true, <String>[], 'Lưu ý dị ứng'),
    (false, <String>[], null),
    (false, ['UNRELATED_WARNING'], null),
    (false, ['ALLERGEN_CHECK_REQUIRED'], 'Cần kiểm tra dị ứng'),
  ]) {
    testWidgets('warning visibility: allergic=$allergic, warnings=$warnings', (
      tester,
    ) async {
      await _openBanner(tester, allergic: allergic, warnings: warnings);
      if (title == null) {
        expect(find.text('Lưu ý dị ứng'), findsNothing);
        expect(find.text('Cần kiểm tra dị ứng'), findsNothing);
      } else {
        expect(find.text(title), findsOneWidget);
      }
      expect(find.textContaining('không bảo đảm an toàn'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('full warning opens in a sheet and closing preserves the page', (
    tester,
  ) async {
    await _openBanner(tester, warnings: ['ALLERGEN_CHECK_REQUIRED']);
    expect(find.text('Kiểm tra nhãn và thành phần.'), findsOneWidget);
    await tester.tap(find.byType(AllergyWarningBanner));
    await tester.pumpAndSettle();
    expect(find.textContaining('không bảo đảm an toàn'), findsOneWidget);
    expect(find.textContaining('Kiểm tra kỹ nhãn'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('không bảo đảm an toàn'), findsNothing);
    expect(find.text('Cần kiểm tra dị ứng'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'red banner and scrollable details: dark=$dark, scale=$scale',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(320, 700));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          final theme = dark ? AppTheme.dark : AppTheme.light;
          await _openBanner(
            tester,
            warnings: ['ALLERGEN_CHECK_REQUIRED'],
            theme: theme,
            textScale: scale,
          );
          final material = tester.widget<Material>(
            find
                .descendant(
                  of: find.byType(AllergyWarningBanner),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(material.color, theme.colorScheme.errorContainer);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byType(AllergyWarningBanner));
          await tester.pumpAndSettle();
          expect(find.textContaining('không bảo đảm an toàn'), findsOneWidget);
          await tester.ensureVisible(find.text('Đóng'));
          await tester.tap(find.text('Đóng'));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('reduced motion opens readable details immediately', (
    tester,
  ) async {
    await _openBanner(tester, allergic: true, reduceMotion: true);
    await tester.tap(find.byType(AllergyWarningBanner));
    await tester.pump();
    expect(find.text('Đóng').hitTestable(), findsOneWidget);
    expect(find.textContaining('không bảo đảm an toàn'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
  });

  testWidgets('banner uses the selected English locale', (tester) async {
    await _openBanner(
      tester,
      warnings: ['ALLERGEN_CHECK_REQUIRED'],
      locale: const Locale('en'),
    );
    expect(find.text('Allergen check required'), findsOneWidget);
    expect(find.text('Check labels and ingredients.'), findsOneWidget);
    expect(find.text('Lưu ý dị ứng'), findsNothing);
  });
}
