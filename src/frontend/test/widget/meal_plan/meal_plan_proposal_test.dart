import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/features/auth/domain/entities/session.dart';
import 'package:sweepfood/features/auth/domain/entities/user.dart';
import 'package:sweepfood/features/auth/presentation/controllers/session_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/personalization_controller.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/features/meal_plan/data/repositories/meal_plan_proposal_repository.dart';
import 'package:sweepfood/features/meal_plan/presentation/controllers/meal_clock.dart';
import 'package:sweepfood/features/meal_plan/presentation/widgets/meal_plan_proposal_sheet.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Api extends Mock implements ApiClient {}

class _Session extends SessionController {
  @override
  Future<Session?> build() async => const Session(
    user: User(id: 'u1', phone: '1', name: 'Test'),
    accessToken: 'a',
    refreshToken: 'r',
  );
}

class _Sync extends SafetySyncController {
  @override
  Future<SafetySyncStatus> build() async => SafetySyncStatus.clear;
}

class _Personalization extends PersonalizationController {
  @override
  PersonalizationState build() => const PersonalizationState();
}

void main() {
  testWidgets('proposal lists dishes before confirmation', (tester) async {
    var now = DateTime.utc(2026, 12, 7, 11, 29);
    final api = _Api();
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body'))).thenAnswer((_) async => {
      'status': 'FEASIBLE', 'warnings': ['ALLERGEN_CHECK_REQUIRED'], 'items': [
        {'recipe_id': 'r1', 'recipe_name': 'Canh rau', 'planned_for': '2026-12-07', 'meal_slot': 'LUNCH', 'servings': 2},
      ],
    });
    final container = ProviderContainer(overrides: [
      mealClockProvider.overrideWithValue(() => now),
      mealPlanProposalRepositoryProvider.overrideWithValue(MealPlanProposalRepository(api)),
      sessionControllerProvider.overrideWith(_Session.new),
      safetySyncControllerProvider.overrideWith(_Sync.new),
      personalizationControllerProvider.overrideWith(_Personalization.new),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionControllerProvider.future);
    await container.read(safetySyncControllerProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('vi'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: MealPlanProposalSheet(planId: 'p1', weekStart: DateTime(2026, 12, 7), servings: 2)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Canh rau'), findsOneWidget);
    expect(find.text('Cần kiểm tra dị ứng'), findsOneWidget);
    await tester.tap(find.text('Cần kiểm tra dị ứng'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Kiểm tra kỹ nhãn'), findsOneWidget);
    await tester.tap(find.text('Đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Xác nhận thực đơn'), findsOneWidget);
    now = DateTime.utc(2026, 12, 7, 11, 30);
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    expect(find.text('Xác nhận thực đơn'), findsNothing);
    expect(find.textContaining('Một bữa trong đề xuất đã qua giờ'), findsOneWidget);
    expect(find.text('Đề xuất thực đơn tuần'), findsOneWidget);
    verifyNever(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body')));
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets('proposal explains an unknown health restriction without claiming safety', (tester) async {
    final api = _Api();
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body'))).thenAnswer((_) async => {
      'status': 'INFEASIBLE',
      'items': <Object>[],
      'warnings': ['NO_ACCOUNTABLE_SAFE_RECIPES'],
      'safety_diagnostic': {
        'recipe_id': 'r1',
        'decisions': [
          {'restriction_type': 'health_condition', 'restriction': 'nguoi_tieu_duong', 'status': 'UNKNOWN', 'reason': 'missing evidence'},
        ],
      },
    });
    final container = ProviderContainer(overrides: [
      mealPlanProposalRepositoryProvider.overrideWithValue(MealPlanProposalRepository(api)),
      sessionControllerProvider.overrideWith(_Session.new),
      safetySyncControllerProvider.overrideWith(_Sync.new),
      personalizationControllerProvider.overrideWith(_Personalization.new),
    ]);
    addTearDown(container.dispose);
    await container.read(sessionControllerProvider.future);
    await container.read(safetySyncControllerProvider.future);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('vi'),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: MealPlanProposalSheet(planId: 'p1', weekStart: DateTime(2026, 12, 7), servings: 2)),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Tiểu đường'), findsOneWidget);
    expect(find.textContaining('Chưa đủ bằng chứng'), findsOneWidget);
    expect(find.textContaining('Kiểm tra kỹ nhãn'), findsNothing);
    expect(find.text('Xác nhận thực đơn'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });
}
