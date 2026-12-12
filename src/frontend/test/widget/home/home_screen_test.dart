import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/home/presentation/controllers/home_controller.dart';
import 'package:sweepfood/features/home/presentation/screens/home_screen.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_health.dart';
import 'package:sweepfood/features/suggestions/domain/entities/suggestion_results.dart';
import 'package:sweepfood/shared/presentation/allergy_warning_banner.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Session extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    user: User(id: 'home-user', phone: '1', name: 'Test'),
    accessToken: 'a',
    refreshToken: 'r',
  );
}

class _Safety extends SafetySyncController {
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 14; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

void main() {
  testWidgets('renders the legacy dashboard and setup reminder', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_Session.new),
          safetySyncControllerProvider.overrideWith(_Safety.new),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);

    expect(find.textContaining('Chào buổi'), findsOneWidget);
    expect(find.text('Hoàn thiện gợi ý cho căn bếp'), findsOneWidget);
    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();
    expect(find.text('Hoàn thiện gợi ý cho căn bếp'), findsNothing);
    expect(find.text('Hôm nay ăn gì?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shows recommendation allergy warnings on the dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_Session.new),
          safetySyncControllerProvider.overrideWith(_Safety.new),
          homeDashboardProvider.overrideWith(
            (ref) async => HomeDashboardData(
              nearExpiryItems: const [],
              suggestions: AsyncData(
                SuggestionResults(
                  const [],
                  warnings: const ['ALLERGEN_CHECK_REQUIRED'],
                ),
              ),
              health: const {PantryHealth.fresh: 1},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);
    final banner = tester.widget<AllergyWarningBanner>(
      find.byType(AllergyWarningBanner),
    );
    expect(banner.warnings, contains('ALLERGEN_CHECK_REQUIRED'));
    expect(find.textContaining('dị ứng'), findsWidgets);
  });

  testWidgets('shows the add-first-ingredient CTA when the pantry is empty', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionControllerProvider.overrideWith(_Session.new),
          safetySyncControllerProvider.overrideWith(_Safety.new),
          homeDashboardProvider.overrideWith(
            (ref) async => const HomeDashboardData(
              nearExpiryItems: [],
              suggestions: AsyncData([]),
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const HomeScreen(),
        ),
      ),
    );
    await _settle(tester);

    expect(find.text('Kho của bạn đang trống'), findsOneWidget);
    expect(find.text('Thêm nguyên liệu đầu tiên'), findsOneWidget);
    expect(find.text('Bữa ăn sắp tới'), findsNothing);
  });
}
