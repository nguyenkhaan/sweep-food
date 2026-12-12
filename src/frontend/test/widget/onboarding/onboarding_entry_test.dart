import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sweepfood/app/router/route_guards.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/config/app_constants.dart';
import 'package:sweepfood/core/storage/prefs.dart';
import 'package:sweepfood/core/widgets/app_logo.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:sweepfood/features/onboarding/presentation/screens/onboarding_intro_screen.dart';
import 'package:sweepfood/features/personalization/presentation/screens/stage1_onboarding_flow_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/widgets/nutrition_disclaimer_banner.dart';

class _Session extends SessionController {
  _Session(this.initial);
  final Session? initial;
  @override
  Future<Session?> build() async => initial;
  void signIn() => state = const AsyncData(_account);
}

const _account = Session(
  user: User(id: 'new-account', phone: '1'),
  accessToken: 'test',
  refreshToken: 'test',
);

final _testRouterProvider = Provider<GoRouter>((ref) {
  final refresh = AuthRouterRefresh(ref);
  final router = GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) => appRedirect(ref, context, state),
    routes: [
      GoRoute(
        path: Routes.splash,
        builder: (_, _) => const Scaffold(body: Text('restoring')),
      ),
      GoRoute(
        path: Routes.welcome,
        builder: (_, _) => const Scaffold(body: Text('welcome')),
      ),
      GoRoute(
        path: Routes.home,
        builder: (_, _) => const Scaffold(body: Text('home')),
      ),
      GoRoute(
        path: Routes.onboardingIntro,
        builder: (_, _) => const OnboardingIntroScreen(),
      ),
      GoRoute(
        path: Routes.onboardingDiet,
        builder: (_, _) => const Stage1OnboardingFlowScreen(),
      ),
      GoRoute(
        path: Routes.onboardingPantry,
        builder: (_, _) => const Scaffold(body: Text('pantry introduction')),
      ),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

void main() {
  Future<ProviderContainer> openApp(
    WidgetTester tester, {
    Session? session = _account,
    bool completed = false,
    ThemeMode mode = ThemeMode.light,
    double textScale = 1,
    bool reduceMotion = false,
    Locale locale = const Locale('vi'),
  }) async {
    SharedPreferences.setMockInitialValues({
      if (completed) '${AppConstants.kOnboardingDone}.new-account': true,
    });
    final prefs = await SharedPreferences.getInstance();
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        sessionControllerProvider.overrideWith(() => _Session(session)),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: mode,
          locale: locale,
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          routerConfig: container.read(_testRouterProvider),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets(
    'first sign-in opens food-profile onboarding and starts its questions',
    (tester) async {
      final container = await openApp(tester, session: null);
      expect(find.text('welcome'), findsOneWidget);
      (container.read(sessionControllerProvider.notifier) as _Session).signIn();
      await tester.pumpAndSettle();
      expect(find.text('Món ăn hợp với bạn'), findsOneWidget);
      expect(find.byType(AppLogo), findsOneWidget);
      expect(find.text('SweepFood'), findsOneWidget);
      expect(find.byType(SvgPicture), findsWidgets);
      await tester.tap(find.text('Thiết lập hồ sơ ăn uống'));
      await tester.pumpAndSettle();
      expect(find.text('Thông tin cơ bản của bạn'), findsOneWidget);
      expect(container.read(onboardingControllerProvider), isFalse);
      await tester.tap(find.byIcon(AppIcons.chevronLeft));
      await tester.pumpAndSettle();
      expect(find.text('Món ăn hợp với bạn'), findsOneWidget);
    },
  );

  testWidgets(
    'compact nutrition note fits a narrow footer and grows at large text',
    (tester) async {
      const copy = 'Gợi ý không thay thế tư vấn y khoa.';
      final font = FontLoader('BeVietnamPro')
        ..addFont(rootBundle.load('assets/fonts/BeVietnamPro-Bold.ttf'));
      await font.load();
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            locale: const Locale('vi'),
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            home: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(scale)),
              child: const Scaffold(
                body: Center(
                  child: SizedBox(
                    width:
                        280, // A 320dp screen with the wizard's horizontal insets.
                    child: NutritionDisclaimerBanner(compact: true),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final paragraph = tester.renderObject<RenderParagraph>(find.text(copy));
        final boxes = paragraph.getBoxesForSelection(
          const TextSelection(baseOffset: 0, extentOffset: copy.length),
        );
        final lineCount = boxes.map((box) => box.top).toSet().length;
        expect(lineCount, scale == 1.0 ? equals(1) : greaterThan(1));
        expect(paragraph.didExceedMaxLines, isFalse);
      }
    },
  );

  testWidgets('steam moves after entry and stays still with reduced motion', (tester) async {
    for (final reduced in [false, true]) {
      await tester.pumpWidget(MaterialApp(
        key: ValueKey(reduced),
        theme: AppTheme.light,
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: const OnboardingIntroScreen(),
        ),
      ));
      await tester.pump();
      final steam = find.byType(Positioned).first;
      final firstTop = tester.widget<Positioned>(steam).top;
      await tester.pump(const Duration(milliseconds: 600));
      final nextTop = tester.widget<Positioned>(steam).top;
      expect(nextTop, reduced ? equals(firstTop) : isNot(equals(firstTop)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('signed-out deep links cannot open the food-profile questions', (
    tester,
  ) async {
    final container = await openApp(tester, session: null);
    container.read(_testRouterProvider).go(Routes.onboardingDiet);
    await tester.pumpAndSettle();
    expect(find.text('welcome'), findsOneWidget);
    expect(find.text('Thông tin cơ bản của bạn'), findsNothing);
  });

  testWidgets(
    'returning account enters home and cannot get stuck in onboarding',
    (tester) async {
      final container = await openApp(tester, completed: true);
      expect(find.text('home'), findsOneWidget);
      container.read(_testRouterProvider).go(Routes.onboardingIntro);
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    },
  );

  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('intro stays usable in $mode at large text on a narrow phone', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final container = await openApp(tester, mode: mode, textScale: 1.5);
      await tester.scrollUntilVisible(
        find.text('Bạn có thể chỉnh sửa sau trong Cài đặt.'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Bạn có thể chỉnh sửa sau trong Cài đặt.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(find.text('pantry introduction'), findsOneWidget);
      expect(container.read(onboardingControllerProvider), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('intro uses the selected English locale', (tester) async {
    await openApp(tester, locale: const Locale('en'));
    expect(find.text('Meals that suit you'), findsOneWidget);
    expect(
      find.text('You can change your answers later in Settings.'),
      findsOneWidget,
    );
    expect(find.text('About you'), findsNothing);
  });

  testWidgets(
    'landscape with large text and reduced motion keeps actions reachable',
    (tester) async {
      tester.view.physicalSize = const Size(812, 375);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await openApp(
        tester,
        mode: ThemeMode.dark,
        textScale: 2,
        reduceMotion: true,
      );
      await tester.scrollUntilVisible(
        find.text('Bạn có thể chỉnh sửa sau trong Cài đặt.'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      expect(find.text('pantry introduction'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
