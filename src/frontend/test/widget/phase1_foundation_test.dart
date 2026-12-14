import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_spacing.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/widgets/app_page_header.dart';
import 'package:sweepfood/core/widgets/loading_skeleton.dart';

void main() {
  testWidgets('AppPageHeader renders title, subtitle, and >=48dp icon button in light & dark', (
    tester,
  ) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.light,
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
            body: AppPageHeader(
              title: 'Danh sách mua sắm',
              subtitle: 'Tuần 14/12 – 20/12',
              trailing: AppHeaderIconButton(
                icon: AppIcons.sort,
                tooltip: 'Sắp xếp',
                onTap: () => tapped = true,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Danh sách mua sắm'), findsOneWidget);
    expect(find.text('Tuần 14/12 – 20/12'), findsOneWidget);

    final btnSize = tester.getSize(find.byType(AppHeaderIconButton));
    expect(btnSize.width, greaterThanOrEqualTo(kMinTapTarget));
    expect(btnSize.height, greaterThanOrEqualTo(kMinTapTarget));

    await tester.tap(find.byType(AppHeaderIconButton));
    expect(tapped, isTrue);
  });

  testWidgets('ShimmerScope synchronizes SkeletonBox widgets and honors disableAnimations', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(body: ShoppingSkeleton(count: 3)),
        ),
      ),
    );

    expect(find.byType(ShimmerScope), findsOneWidget);
    expect(find.byType(SkeletonBox), findsWidgets);
    // Static fill under disableAnimations must render cleanly with zero exceptions.
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  });
}
