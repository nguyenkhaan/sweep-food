import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:sweepfood/app/router/routes.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/presentation/screens/receipt_review_screen.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

import '../../helpers/ingest_fixtures.dart';

void main() {
  testWidgets(
    'ReceiptReviewScreen renders parsed items list and selection actions',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: ReceiptReviewScreen(job: receiptScanJob()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hóa đơn — 6 mục'), findsOneWidget);
      expect(find.text('Bách Hóa Xanh · 05/09'), findsOneWidget);
      expect(find.text('Cà chua bi'), findsOneWidget);
      expect(find.text('Trứng gà'), findsOneWidget);
      expect(find.text('Thịt ba chỉ'), findsOneWidget);
      expect(find.text('Thêm 6 mục vào kho'), findsOneWidget);

      await tester.tap(find.text('Bỏ chọn tất cả'));
      await tester.pumpAndSettle();

      expect(find.text('Chọn ít nhất 1 mục'), findsOneWidget);
    },
  );

  testWidgets(
    'ReceiptReviewScreen shows a partial-result recovery flow when no items were extracted',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 1800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const ReceiptReviewScreen(
              job: ScanJob(
                id: 'partial-receipt',
                type: ScanType.receipt,
                rawText: 'HOA DON BAN HANG',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa tách được nguyên liệu'), findsOneWidget);
      expect(find.text('Nội dung AI đọc được'), findsOneWidget);
      expect(find.text('HOA DON BAN HANG'), findsOneWidget);
      expect(find.text('Nhập tay'), findsOneWidget);
      expect(find.text('Chụp lại'), findsWidgets);
      expect(find.text('Chọn ít nhất 1 mục'), findsNothing);
    },
  );

  testWidgets('fridge review shows missing quantity without receipt details', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const ReceiptReviewScreen(
            job: ScanJob(
              id: 'fridge',
              type: ScanType.fridge,
              storeName: 'Hidden store',
              warnings: ['ITEMS_IN_OPAQUE_CONTAINERS'],
              items: [ParsedItemDraft(name: 'Cà chua', photoConfidence: 'LOW', photoNote: 'Bị che một phần')],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Duyệt nguyên liệu'), findsOneWidget);
    expect(find.text('Hidden store'), findsNothing);
    expect(find.textContaining('Chưa có số lượng'), findsOneWidget);
    expect(find.textContaining('AI chưa chắc'), findsOneWidget);
    expect(find.text('Bị che một phần'), findsOneWidget);
    expect(find.textContaining('hộp kín'), findsOneWidget);
  });

  testWidgets(
    'fridge edit sheet hides manual-name button and keeps remove item cleanly visible',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const ReceiptReviewScreen(
              job: ScanJob(
                id: 'fridge-edit',
                type: ScanType.fridge,
                items: [ParsedItemDraft(name: 'Cà chua')],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Sửa').first);
      await tester.pumpAndSettle();

      expect(find.text('Dùng tên nhập tay'), findsNothing);
      expect(find.text('Xóa mục này'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('fridge review labels AI-estimated quantities clearly', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('vi'),
          supportedLocales: AppL10n.supportedLocales,
          localizationsDelegates: AppL10n.localizationsDelegates,
          theme: AppTheme.light,
          home: const ReceiptReviewScreen(
            job: ScanJob(
              id: 'fridge-est',
              type: ScanType.fridge,
              items: [
                ParsedItemDraft(
                  name: 'Rau muống',
                  quantity: 300,
                  photoConfidence: 'HIGH',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('~300 g (ước lượng)'), findsOneWidget);
    expect(find.textContaining('Ngăn mát'), findsOneWidget);
  });

  testWidgets(
    'fridge edit sheet formats whole-number quantity as integer instead of 300.0',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final router = GoRouter(
        initialLocation: '/review',
        routes: [
          GoRoute(
            path: '/review',
            builder: (context, state) => const ReceiptReviewScreen(
              job: ScanJob(
                id: 'fridge-qty',
                type: ScanType.fridge,
                items: [
                  ParsedItemDraft(
                    name: 'Rau xà lách',
                    quantity: 300.0,
                    photoConfidence: 'HIGH',
                  ),
                  ParsedItemDraft(
                    name: 'Thịt bò',
                    quantity: 1.5,
                    unit: MeasurementUnit.kilogram,
                    photoConfidence: 'HIGH',
                  ),
                ],
              ),
            ),
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Sửa').first);
      await tester.pumpAndSettle();

      expect(find.text('300'), findsOneWidget);
      expect(find.text('300.0'), findsNothing);
      await tester.tap(find.text('Lưu'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byTooltip('Sửa').at(1));
      await tester.tap(find.byTooltip('Sửa').at(1));
      await tester.pumpAndSettle();

      expect(find.text('1.5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'fridge review always shows manual-add tile even without ITEMS_IN_OPAQUE_CONTAINERS and appends returned draft',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final router = GoRouter(
        initialLocation: '/review',
        routes: [
          GoRoute(
            path: '/review',
            builder: (context, state) => const ReceiptReviewScreen(
              job: ScanJob(
                id: 'fridge-open',
                type: ScanType.fridge,
                warnings: [],
                items: [
                  ParsedItemDraft(
                    name: 'Cải bó xôi',
                    quantity: 300,
                    photoConfidence: 'HIGH',
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: '${Routes.pantry}/${Routes.addIngredient}',
            builder: (context, state) {
              expect(state.uri.queryParameters['returnDraft'], 'true');
              return Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => context.pop(
                      const ParsedItemDraft(
                        name: 'Hành tây',
                        quantity: 2,
                        unit: MeasurementUnit.piece,
                      ),
                    ),
                    child: const Text('Pop draft'),
                  ),
                ),
              );
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final manualAddTile = find.text(
        'Thiếu nguyên liệu trong ảnh? Chạm để thêm tay.',
      );
      expect(manualAddTile, findsOneWidget);
      await tester.tap(manualAddTile);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Pop draft'));
      await tester.pumpAndSettle();

      expect(find.text('Hành tây'), findsOneWidget);
      expect(find.text('Thêm 2 mục vào kho'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
