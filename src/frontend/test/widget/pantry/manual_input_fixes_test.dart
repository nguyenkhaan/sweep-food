import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_icons.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/network/api_client.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/network_providers.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/presentation/screens/receipt_review_screen.dart';
import 'package:sweepfood/features/pantry/domain/entities/pantry_item.dart';
import 'package:sweepfood/features/pantry/presentation/controllers/pantry_list_controller.dart';
import 'package:sweepfood/features/pantry/presentation/screens/add_ingredient_screen.dart';
import 'package:sweepfood/features/pantry/presentation/screens/pantry_screen.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_group_card.dart';
import 'package:sweepfood/l10n/app_localizations.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';
import 'package:sweepfood/shared/domain/storage_tier.dart';

class _MockApiClient extends Mock implements ApiClient {}

class _CrossUnitPantry extends PantryListController {
  @override
  Future<List<PantryItem>> build() async {
    final base = PantryItem(
      id: 'lot-1',
      ingredientId: 'ing-cuke',
      name: 'Dưa chuột',
      category: '',
      quantity: 1,
      unit: MeasurementUnit.kilogram,
      storageTier: StorageTier.fridge,
      addedAt: DateTime(2026, 12, 14),
      source: PantrySource.manual,
      status: PantryItemStatus.active,
      expiryDate: DateTime.now().add(const Duration(days: 4)),
    );
    return [
      base,
      base.copyWith(id: 'lot-2', quantity: 3000, unit: MeasurementUnit.gram),
    ];
  }
}

void main() {
  testWidgets(
    'AddIngredientScreen handles 6-digit quantity, bottom-sheet unit picker, conversion hint, and long suggestions on 360x800 without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _MockApiClient();
      when(
        () => api.get(ApiPaths.ingredients, query: any(named: 'query')),
      ).thenAnswer(
        (_) async => {
          'items': [
            {
              'id': 'ing-potato',
              'name': 'Khoai tây',
              'category': {'id': 'cat-1', 'name': 'Khoai củ và sản phẩm chế biến'},
              'default_unit': 'GRAM',
            },
            {
              'id': 'ing-long',
              'name': 'Cà chua đóng hộp (xốt / paste cà chua đậm đặc xuất khẩu)',
              'category': {'id': 'cat-2', 'name': 'Đồ hộp'},
              'default_unit': 'GRAM',
            },
          ],
          'total': 2,
          'page': 1,
          'per_page': 8,
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const AddIngredientScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Long autocomplete chip must not overflow on 360px screen.
      await tester.enterText(find.byType(TextField).first, 'Khoai tây');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Cà chua đóng hộp'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Khoai tây').last);
      await tester.pumpAndSettle();

      // 2. Quantity field keeps plenty of width so 6-digit numbers do not clip.
      final qtyField = find.byType(TextField).at(1);
      expect(tester.getSize(qtyField).width, greaterThanOrEqualTo(90));
      await tester.enterText(qtyField, '100000');
      await tester.pumpAndSettle();
      expect(find.text('100000'), findsOneWidget);

      // 3. Unit combobox uses a compact bottom sheet (not DropdownButton) and
      // displays live conversion preview for `củ`.
      expect(find.byType(DropdownButton<MeasurementUnit>), findsNothing);
      await tester.tap(find.text('g').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Chọn đơn vị'), findsOneWidget);

      await tester.ensureVisible(find.text('củ').last);
      await tester.tap(find.text('củ').last);
      await tester.pumpAndSettle();

      await tester.enterText(qtyField, '1');
      await tester.pumpAndSettle();
      expect(
        find.text('Sẽ quy đổi khi lưu: 1 củ ≈ 120 g'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'PantryScreen groups the same ingredient stored in kg and g into one tile',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            pantryListControllerProvider.overrideWith(_CrossUnitPantry.new),
          ],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const PantryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final groupCard = find.byType(PantryGroupCard);
      expect(
        find.descendant(of: groupCard, matching: find.text('2 lô')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: groupCard, matching: find.textContaining('4 kg')),
        findsNothing,
      );
      expect(
        find.descendant(of: groupCard, matching: find.textContaining('Ngăn mát')),
        findsNothing,
      );
      await tester.tap(find.text('2 lô'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pantry-row-lot-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('pantry-row-lot-2')), findsOneWidget);
      expect(find.textContaining('1 kg'), findsOneWidget);
      expect(find.textContaining('3000 g'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'ReceiptReviewScreen edit sheet opens bottom-sheet unit picker without overflow on 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _MockApiClient();
      when(
        () => api.get(ApiPaths.ingredients, query: any(named: 'query')),
      ).thenAnswer(
        (_) async => {
          'items': [
            {
              'id': 'ing-rosemary',
              'name': 'Hương thảo khô (rosemary)',
              'category': {'id': 'cat-1', 'name': 'Gia vị'},
              'default_unit': 'GRAM',
            },
          ],
          'total': 1,
          'page': 1,
          'per_page': 8,
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const ReceiptReviewScreen(
              job: ScanJob(
                id: 'fridge-1',
                type: ScanType.fridge,
                items: [
                  ParsedItemDraft(
                    name: 'Hương thảo khô (rosemary)',
                    quantity: 0,
                    unit: MeasurementUnit.piece,
                    ingredientId: 'ing-rosemary',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(AppIcons.edit).first);
      await tester.pumpAndSettle();

      expect(find.byType(DropdownButtonFormField<MeasurementUnit>), findsNothing);
      await tester.ensureVisible(find.text('cái').last);
      await tester.tap(find.text('cái').last);
      await tester.pumpAndSettle();
      expect(find.text('KHỐI LƯỢNG'), findsOneWidget);

      await tester.ensureVisible(find.text('bó').last);
      await tester.tap(find.text('bó').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Đơn vị bó sẽ lưu thành phần trong kho'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'AddIngredientScreen keeps suggestions visible while scrolling down and after keyboard dismiss',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final api = _MockApiClient();
      when(
        () => api.get(ApiPaths.ingredients, query: any(named: 'query')),
      ).thenAnswer(
        (_) async => {
          'items': [
            for (final entry in [
              ('ing-1', 'Bánh khoai', 'Tinh bột'),
              ('ing-2', 'Bánh khoai sọ chiên', 'Tinh bột'),
              ('ing-3', 'Bánh tôm', 'Tinh bột'),
              ('ing-4', 'Bột khoai lang', 'Tinh bột'),
              ('ing-5', 'Bột khoai riềng (bột đao)', 'Tinh bột'),
              ('ing-6', 'Bột khoai tây (lọc)', 'Tinh bột'),
              ('ing-7', 'Bột năng', 'Tinh bột'),
              ('ing-8', 'Khoai lang tím', 'Khoai củ và sản phẩm chế biến'),
            ])
              {
                'id': entry.$1,
                'name': entry.$2,
                'category': {'id': 'cat-1', 'name': entry.$3},
                'default_unit': 'GRAM',
              },
          ],
          'total': 8,
          'page': 1,
          'per_page': 8,
        },
      );
      when(
        () => api.post(
          ApiPaths.extractionText,
          body: any(named: 'body'),
          headers: any(named: 'headers'),
        ),
      ).thenAnswer(
        (_) async => <String, dynamic>{
          'items': <Map<String, dynamic>>[],
          'warnings': <String>['NO_ITEMS_EXTRACTED'],
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: MaterialApp(
            locale: const Locale('vi'),
            supportedLocales: AppL10n.supportedLocales,
            localizationsDelegates: AppL10n.localizationsDelegates,
            theme: AppTheme.light,
            home: const AddIngredientScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Khoai');
      await tester.pumpAndSettle();
      expect(find.text('Bánh khoai'), findsOneWidget);
      expect(find.text('Khoai lang tím'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -250));
      await tester.pumpAndSettle();

      expect(find.text('Khoai lang tím'), findsOneWidget);
      verifyNever(
        () => api.post(
          ApiPaths.extractionText,
          body: any(named: 'body'),
          headers: any(named: 'headers'),
        ),
      );
      expect(tester.takeException(), isNull);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('Khoai lang tím'), findsOneWidget);

      await tester.ensureVisible(find.text('Khoai lang tím'));
      await tester.tap(find.text('Khoai lang tím'));
      await tester.pumpAndSettle();

      expect(find.text('Khoai lang tím'), findsOneWidget);
      expect(find.text('Bánh khoai'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
