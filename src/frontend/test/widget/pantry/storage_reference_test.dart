import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/storage_reference.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

void main() {
  testWidgets(
    'shows the selected reference; scope, other options and source open on demand',
    (tester) async {
      const guide = {
        'scope': 'Chỉ gà nguyên con.',
        'REFRIGERATED': '1–2 ngày',
        'FROZEN': '12 tháng',
        'source': 'USDA FoodKeeper',
        'url': 'https://example.org/source',
      };
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          theme: AppTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: StorageReference(guide: guide, tier: StorageTier.fridge),
            ),
          ),
        ),
      );
      expect(find.text('1–2 ngày'), findsOneWidget);
      expect(find.text('Chỉ gà nguyên con.'), findsNothing);
      expect(find.textContaining('12 tháng'), findsNothing);
      expect(find.text('USDA FoodKeeper'), findsNothing);
      await tester.tap(find.text('Ngăn khác & nguồn tham khảo'));
      await tester.pumpAndSettle();
      expect(find.text('Chỉ gà nguyên con.'), findsOneWidget);
      expect(find.textContaining('12 tháng'), findsOneWidget);
      expect(find.text('USDA FoodKeeper'), findsOneWidget);
    },
  );
  testWidgets('applies a reference date only after confirming its conditions', (tester) async {
    DateTime? selected;
    const guide = {
      'scope': 'Chỉ gà nguyên con.',
      'REFRIGERATED': '1–2 ngày',
      'remind_REFRIGERATED': 'P1D',
      'source': 'USDA FoodKeeper',
      'url': 'https://example.org/source',
    };
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(
        body: SingleChildScrollView(
          child: StorageReference(
            guide: guide,
            tier: StorageTier.fridge,
            onReminder: (date) => selected = date,
          ),
        ),
      ),
    ));
    final action = find.text('Dùng ngày này');
    expect(action, findsOneWidget);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('Chỉ gà nguyên con.'), findsOneWidget);
    final dialogButtons = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton));
    await tester.tap(dialogButtons.first);
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.tap(action);
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).last);
    await tester.pumpAndSettle();
    expect(selected, isNotNull);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    expect(DateUtils.isSameDay(selected, tomorrow), isTrue);
  });
  test('long intervals use 15 days while short intervals keep their duration', () {
    final now = DateTime.now();
    for (final entry in {
      'P30D': 30,
      'P31D': 15,
      'P4W': 28,
      'P5W': 15,
      'P2M': 15,
      'P1Y': 15,
    }.entries) {
      final date = StorageReference.recommendedDate(
        {'remind_FROZEN': entry.key},
        StorageTier.freezer,
      );
      expect(DateUtils.isSameDay(date, now.add(Duration(days: entry.value))), isTrue, reason: entry.key);
    }
    final oneMonth = StorageReference.recommendedDate(
      {'remind_FROZEN': 'P1M'},
      StorageTier.freezer,
    );
    final month = DateTime(now.year, now.month + 1);
    final lastDay = DateUtils.getDaysInMonth(month.year, month.month);
    expect(DateUtils.isSameDay(oneMonth, DateTime(month.year, month.month, now.day.clamp(1, lastDay))), isTrue);
  });

  testWidgets('a long freezer reference suggests an earlier check', (tester) async {
    DateTime? selected;
    final guide = {
      'scope': 'Chỉ gà nguyên con.',
      'FROZEN': '12 tháng',
      'remind_FROZEN': 'P1Y',
      'source': 'USDA FoodKeeper',
      'url': 'https://example.org/source',
    };
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      theme: AppTheme.light,
      home: Scaffold(body: SingleChildScrollView(child: StorageReference(
        guide: guide, tier: StorageTier.freezer, onReminder: (date) => selected = date,
      ))),
    ));
    expect(find.text('12 tháng'), findsOneWidget);
    await tester.tap(find.text('Dùng ngày này'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).last);
    await tester.pumpAndSettle();
    final checkDate = DateTime.now().add(const Duration(days: 15));
    expect(DateUtils.isSameDay(selected, checkDate), isTrue);
    await tester.tap(find.text('Ngăn khác & nguồn tham khảo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('12 tháng'), findsWidgets);
  });
}
