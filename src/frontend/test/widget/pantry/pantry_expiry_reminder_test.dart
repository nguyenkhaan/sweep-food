import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/pantry/presentation/screens/pantry_screen.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_expiry_reminder.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

import '../../helpers/test_providers.dart';

class _Stock extends PantryListController {
  _Stock(this.items);
  final Future<List<PantryItem>> items;
  @override
  Future<List<PantryItem>> build() => items;
}

final _past = PantryItem(
  id: 'old',
  ingredientId: 'spinach',
  name: 'Cải bó xôi',
  category: '',
  quantity: 2,
  unit: MeasurementUnit.gram,
  storageTier: StorageTier.fridge,
  addedAt: DateTime.utc(2020),
  expiryDate: DateTime.utc(2021),
  source: PantrySource.manual,
  status: PantryItemStatus.active,
);

List<PantryItem> get _notOverdue => [
  _past.copyWith(
    id: 'later',
    name: 'Lô còn hạn',
    expiryDate: DateTime.utc(2099),
  ),
  _past.copyWith(
    id: 'spoiled',
    name: 'Hỏng trước hạn',
    expiryDate: DateTime.utc(2099),
    freshCheckSpoiled: true,
  ),
  _past.copyWith(id: 'unknown', name: 'Chưa có hạn', expiryDate: null),
  _past.copyWith(id: 'empty', name: 'Lô rỗng', quantity: 0),
  _past.copyWith(id: 'removed', name: 'Đã bỏ', status: PantryItemStatus.used),
];

Future<GoRouter> _open(
  WidgetTester tester,
  Future<List<PantryItem>> stock,
) async {
  final router = GoRouter(
    initialLocation: Routes.home,
    routes: [
      ShellRoute(
        builder: (_, _, child) =>
            PantryExpiryReminder(atTabRoot: true, child: child),
        routes: [
          GoRoute(
            path: Routes.home,
            builder: (_, _) => const Scaffold(body: Text('Home')),
          ),
          GoRoute(
            path: Routes.pantry,
            builder: (_, state) =>
                PantryScreen(healthFilter: state.uri.queryParameters['health']),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...confirmedSafetyOverrides(),
        pantryListControllerProvider.overrideWith(() => _Stock(stock)),
      ],
      child: MaterialApp.router(
        locale: const Locale('vi'),
        theme: AppTheme.light,
        supportedLocales: AppL10n.supportedLocales,
        localizationsDelegates: AppL10n.localizationsDelegates,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets(
    'opening review counts expired batches, not ingredient types, and shows only those batches',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(440, 920));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final pending = Completer<List<PantryItem>>();
      final router = await _open(tester, pending.future);
      expect(find.byType(Dialog), findsNothing);
      pending.complete([
        _past,
        _past.copyWith(id: 'second', quantity: 5),
        ..._notOverdue,
      ]);
      await tester.pumpAndSettle();
      expect(find.text('Có 2 lô thực phẩm đã quá hạn'), findsOneWidget);
      await tester.tap(find.text('Xem lô quá hạn'));
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.toString(),
        Routes.overduePantry,
      );
      await tester.tap(find.text(_past.name));
      await tester.pumpAndSettle();
      expect(find.textContaining('2 g ·'), findsOneWidget);
      expect(find.textContaining('5 g ·'), findsOneWidget);
      for (final item in _notOverdue) {
        expect(find.text(item.name), findsNothing);
      }
    },
  );

  testWidgets(
    'decide later keeps stock and does not repeat when reopening Home',
    (tester) async {
      final router = await _open(tester, Future.value([_past]));
      expect(find.text('Có 1 lô thực phẩm đã quá hạn'), findsOneWidget);
      await tester.tap(find.text('Để sau'));
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.text('Home')),
      );
      container.invalidate(pantryListControllerProvider);
      router.go(Routes.pantry);
      await tester.pumpAndSettle();
      expect(find.text(_past.name), findsOneWidget);
      router.go(Routes.home);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    },
  );

  testWidgets(
    'future, unknown, empty, removed and not-yet-expired spoiled batches do not trigger the reminder',
    (tester) async {
      await _open(tester, Future.value(_notOverdue));
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
    },
  );
}
