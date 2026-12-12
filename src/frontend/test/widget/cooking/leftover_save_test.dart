import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/cooking/domain/entities/cook_result.dart';
import 'package:sweepfood/features/cooking/domain/entities/cooked_food.dart';
import 'package:sweepfood/features/cooking/presentation/controllers/leftover_controller.dart';
import 'package:sweepfood/features/cooking/presentation/screens/cook_result_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

class _Save extends LeftoverController {
  final requests = <Map<String, dynamic>>[];
  final response = Completer<void>();

  @override
  Future<void> save(CookedFood food) async {
    requests.add(food.toBody());
    if (requests.length == 1) throw TimeoutException('Response lost');
    await response.future;
  }
}

void main() {
  testWidgets(
    'leftovers retry unchanged after timeout and lock after success',
    (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final save = _Save();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [leftoverControllerProvider.overrideWith(() => save)],
          child: MaterialApp(
            theme: AppTheme.dark,
            locale: const Locale('vi'),
            localizationsDelegates: AppL10n.localizationsDelegates,
            supportedLocales: AppL10n.supportedLocales,
            home: const CookResultScreen(
              result: CookResult(
                sessionId: 'session',
                dishName: 'Canh',
                servings: 2,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Đã ghi nhận món nấu, không trừ nguyên liệu.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Lưu phần ăn thừa'));
      await tester.pumpAndSettle();
      final plus = find.byIcon(AppIcons.add);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      await tester.tap(plus, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('2 phần'), findsOneWidget);
      expect(find.text('3 phần'), findsNothing);
      await tester.tap(find.text('Sau 1 ngày'));
      await tester.pumpAndSettle();
      final button = find.text('Lưu phần thừa');
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(save.requests, hasLength(1));
      expect(save.requests.single['quantity'], 2);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pump();
      expect(save.requests, hasLength(2));
      expect(save.requests.first, save.requests.last);
      save.response.complete();
      await tester.pumpAndSettle();
      expect(find.text('Đã lưu phần thừa vào kho'), findsOneWidget);
      expect(find.text('Lưu phần ăn thừa'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
