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
    final api = _Api();
    when(() => api.post(ApiPaths.mealPlanProposals, body: any(named: 'body'))).thenAnswer((_) async => {
      'status': 'FEASIBLE', 'warnings': <String>[], 'items': [
        {'recipe_id': 'r1', 'recipe_name': 'Canh rau', 'planned_for': '2026-12-07', 'meal_slot': 'LUNCH', 'servings': 2},
      ],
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
    expect(find.text('Canh rau'), findsOneWidget);
    expect(find.text('Xác nhận thực đơn'), findsOneWidget);
    verifyNever(() => api.post(ApiPaths.mealPlanProposalItems('p1'), body: any(named: 'body')));
  });
}
