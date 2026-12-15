import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/app/theme/app_theme.dart';
import 'package:sweepfood/core/media/ingredient_photo.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/widgets/ingredient_thumbnail.dart';
import 'package:sweepfood/features/ingest/data/datasources/scan_remote_data_source.dart';
import 'package:sweepfood/features/ingest/data/repositories/scan_repository_impl.dart';
import 'package:sweepfood/features/ingest/domain/entities/parsed_item_draft.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/features/ingest/presentation/screens/receipt_review_screen.dart';
import 'package:sweepfood/features/ingest/presentation/widgets/ingredient_crop_screen.dart';
import 'package:sweepfood/features/pantry/data/datasources/pantry_remote_data_source.dart';
import 'package:sweepfood/features/pantry/data/models/pantry_item_dto.dart';
import 'package:sweepfood/features/pantry/presentation/widgets/pantry_item_tile.dart';
import 'package:sweepfood/l10n/app_localizations.dart';

import '../../helpers/mocks.dart';

File _source() {
  final file = File(
    '${Directory.systemTemp.createTempSync('fridge').path}/photo.png',
  );
  addTearDown(() => file.parent.deleteSync(recursive: true));
  final image = img.Image(width: 240, height: 120);
  for (final pixel in image) {
    pixel.setRgb(pixel.x < 120 ? 255 : 0, 0, pixel.x < 120 ? 0 : 255);
  }
  return file..writeAsBytesSync(img.encodePng(image));
}

Widget _app(Widget child) => MaterialApp(
  locale: const Locale('vi'),
  supportedLocales: AppL10n.supportedLocales,
  localizationsDelegates: AppL10n.localizationsDelegates,
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

img.Pixel _center(String url) {
  expect(url.length, lessThanOrEqualTo(maxThumbnailLength));
  final photo = img.decodeJpg(
    base64Decode(url.substring(thumbnailPrefix.length)),
  )!;
  expect(photo.width, 144);
  return photo.getPixel(72, 72);
}

void main() {
  test('portrait and landscape crops stay inside the source at the edges', () {
    for (final size in [const Size(100, 300), const Size(300, 100)]) {
      final rect = initialCrop(size, [.9, .9, .1, .1]);
      expect(rect.width, rect.height);
      expect(rect.right, lessThanOrEqualTo(size.width));
      expect(rect.bottom, lessThanOrEqualTo(size.height));
      expect(initialCrop(size, normalizedCrop(size, rect)), rect);
    }
  });

  testWidgets(
    'scan crops separate pixels and a reloaded batch shows its own image',
    (tester) async {
      final source = _source();
      final api = MockApiClient();
      when(
        () => api.postMultipart(
          ApiPaths.extractionPhotoIngredients,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).thenAnswer(
        (_) async => {
          'request_id': 'scan',
          'fields': {
            'line_items': [
              for (final (index, box) in [
                [0, 0, .5, 1],
                [.5, 0, .5, 1],
                [.9, 0, .5, 1],
              ].indexed)
                {
                  'name': 'food $index',
                  'quantity': 1,
                  'unit': 'PIECE',
                  'bounding_box': box,
                },
            ],
          },
        },
      );
      final repo = ScanRepositoryImpl(ScanRemoteDataSource(api));
      final result = await tester.runAsync(() => repo.scanFridge(source.path));
      final job = result!.fold((failure) => fail('$failure'), (value) => value);
      expect(_center(job.items.first.mediaUrl!).r, greaterThan(230));
      expect(_center(job.items[1].mediaUrl!).b, greaterThan(230));
      expect(job.items.last.mediaUrl, isNull);
      final body = PantryRemoteDataSource.draftToBody(
        job.items[1].toPantryItemDraft(),
      );
      expect(body['media_url'], job.items[1].mediaUrl);
      expect(body.toString(), isNot(contains(source.path)));
      final batch = PantryItemDto.fromJson({
        ...body,
        'id': 'batch',
        'ingredient_name': 'food 1',
        'current_quantity': 1,
        'created_at': '2026-12-01T12:00:00Z',
      }).toEntity();
      await tester.pumpWidget(_app(PantryItemTile(item: batch)));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(IngredientThumbnail),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'review on a small phone lets a user frame an item without AI coordinates',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final job = ScanJob(
        id: 'review',
        type: ScanType.fridge,
        sourcePath: _source().path,
        items: const [ParsedItemDraft(name: 'Táo', quantity: 1)],
      );
      await tester.pumpWidget(
        ProviderScope(child: _app(ReceiptReviewScreen(job: job))),
      );
      await tester.pumpAndSettle();
      final button = find.byTooltip('Cắt ảnh · Táo');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
      for (var i = 0; i < 100 && find.byType(Slider).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      final overview = find.descendant(
        of: find.byType(IngredientCropScreen),
        matching: find.byType(RawImage),
      );
      final topLeft = tester.getTopLeft(overview);
      await tester.tapAt(topLeft + const Offset(85, 24));
      await tester.pump();
      await tester.ensureVisible(find.text('Dùng ảnh này'));
      await tester.tap(find.text('Dùng ảnh này'));
      for (
        var i = 0;
        i < 100 && find.byType(IngredientCropScreen).evaluate().isNotEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
      final thumb = tester.widget<IngredientThumbnail>(
        find.byType(IngredientThumbnail),
      );
      expect(_center(thumb.mediaUrl!).b, greaterThan(230));
    },
  );

  testWidgets('manual crop can pan from the left item to the right and save', (
    tester,
  ) async {
    final source = _source();
    ParsedItemDraft? result;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await Navigator.push<ParsedItemDraft>(
                context,
                MaterialPageRoute(
                  builder: (_) => IngredientCropScreen(
                    path: source.path,
                    item: const ParsedItemDraft(
                      name: 'Táo',
                      boundingBox: [0, 0, .5, 1],
                    ),
                  ),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pump();
    for (var i = 0; i < 50 && find.byType(Slider).evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    final crop = find.byWidgetPredicate(
      (w) => w is GestureDetector && w.onScaleUpdate != null,
    );
    expect(crop, findsOneWidget);
    await tester.drag(crop, Offset(-tester.getSize(crop).width, 0));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Dùng ảnh này'));
    await tester.runAsync(() async {
      await tester.tap(find.text('Dùng ảnh này'));
    });
    for (var i = 0; i < 100 && result == null; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(_center(result!.mediaUrl!).b, greaterThan(230));
  });
}
