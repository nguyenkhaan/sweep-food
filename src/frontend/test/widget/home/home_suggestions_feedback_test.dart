import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';
import 'package:sweepfood/features/home/presentation/widgets/home_suggestions_feedback.dart';
import 'package:sweepfood/features/suggestions/domain/entities/dish_suggestion.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

void main() {
  Future<void> showFeedback(
    WidgetTester tester,
    AsyncValue<List<DishSuggestion>> value, {
    VoidCallback? onRetry,
    VoidCallback? onViewSuggestions,
    ThemeMode mode = ThemeMode.light,
  }) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('vi'),
      supportedLocales: AppL10n.supportedLocales,
      localizationsDelegates: AppL10n.localizationsDelegates,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: Scaffold(
        body: HomeSuggestionsFeedback(
          value: value,
          onRetry: onRetry ?? () {},
          onViewSuggestions: onViewSuggestions ?? () {},
        ),
      ),
    ),
  );

  for (final mode in ThemeMode.values.where(
    (mode) => mode != ThemeMode.system,
  )) {
    testWidgets('empty response explains no matching recipes in $mode', (
      tester,
    ) async {
      var openedSuggestions = false;
      await showFeedback(
        tester,
        const AsyncData([]),
        mode: mode,
        onViewSuggestions: () => openedSuggestions = true,
      );
      expect(find.text('Chưa có món hợp với hồ sơ hiện tại'), findsOneWidget);
      expect(find.textContaining('Chưa tải được'), findsNothing);
      expect(find.text('Thử lại'), findsNothing);
      await tester.tap(find.text('Xem tất cả'));
      expect(openedSuggestions, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'a failed request offers retry and can recover to an empty response',
    (tester) async {
      final state = ValueNotifier<AsyncValue<List<DishSuggestion>>>(
        const AsyncError(NetworkFailure(), StackTrace.empty),
      );
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: Scaffold(
            body: ValueListenableBuilder(
              valueListenable: state,
              builder: (context, value, _) => HomeSuggestionsFeedback(
                value: value,
                onRetry: () => state.value = const AsyncData([]),
                onViewSuggestions: () {},
              ),
            ),
          ),
        ),
      );
      expect(find.textContaining('Không có kết nối mạng'), findsOneWidget);
      expect(find.text('Chưa có món hợp với hồ sơ hiện tại'), findsNothing);
      await tester.tap(find.text('Thử lại'));
      await tester.pump();
      expect(find.text('Chưa có món hợp với hồ sơ hiện tại'), findsOneWidget);
      expect(find.text('Thử lại'), findsNothing);
    },
  );

  testWidgets(
    'pending recommendations show a delayed skeleton instead of an error',
    (tester) async {
      await showFeedback(tester, const AsyncLoading());
      expect(find.byType(SkeletonBox), findsNothing);
      expect(find.text('Thử lại'), findsNothing);
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.byType(SkeletonBox), findsOneWidget);
      expect(find.text('Chưa có món hợp với hồ sơ hiện tại'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('server failure does not claim an empty result', (tester) async {
    await showFeedback(
      tester,
      const AsyncError(ServerFailure(), StackTrace.empty),
    );
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('Chưa có món hợp với hồ sơ hiện tại'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });
}
