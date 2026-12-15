import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sweepfood/core/error/app_exception.dart';
import 'package:sweepfood/core/error/failure.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/mock_api_client.dart' as fixtures;
import 'package:sweepfood/core/utils/result.dart';
import 'package:sweepfood/features/ingest/data/datasources/scan_remote_data_source.dart';
import 'package:sweepfood/features/ingest/data/repositories/scan_repository_impl.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_job.dart';
import 'package:sweepfood/features/ingest/domain/entities/scan_type.dart';
import 'package:sweepfood/shared/domain/measurement_unit.dart';

import '../../helpers/mocks.dart';

void main() {
  late MockApiClient api;
  late ScanRepositoryImpl repo;

  setUp(() {
    api = MockApiClient();
    repo = ScanRepositoryImpl(ScanRemoteDataSource(api));
  });

  ScanJob rightOrFail(Result<ScanJob> result) =>
      result.fold((f) => fail('expected Right, got $f'), (job) => job);

  test(
    'scanLabel maps backend ExtractionResponse to a ScanJob and keeps image path',
    () async {
      when(
        () => api.postMultipart(
          ApiPaths.extractionOcrLabel,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).thenAnswer(
        (_) async => {
          'request_id': '00000000-0000-0000-0000-000000000001',
          'status': 'SUCCEEDED',
          'provider': 'MOCK_OCR',
          'raw_text': 'Mock OCR label output',
          'fields': {
            'ingredient_name': 'Whole Milk',
            'quantity': 1.0,
            'unit': 'LITER',
            'packaged_at': '2026-08-28',
            'expires_at': '2026-09-05',
            'raw_name': 'sua tuoi',
            'master_ingredient_id': 'ing-9',
          },
          'confidence': {'ingredient_name': 0.95, 'expires_at': 0.75},
          'warnings': <String>[],
          'persisted': false,
        },
      );

      final job = rightOrFail(await repo.scanLabel('/tmp/label.jpg'));
      verify(
        () => api.postMultipart(
          ApiPaths.extractionOcrLabel,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: const Duration(seconds: 75),
        ),
      ).called(1);
      expect(job.type, ScanType.label);
      expect(job.sourcePath, '/tmp/label.jpg');
      expect(job.items, hasLength(1));
      expect(job.items.single.name, 'Whole Milk');
      expect(job.items.single.quantity, 1.0);
      expect(job.items.single.unit, MeasurementUnit.liter);
      expect(job.items.single.priceVnd, isNull);
      expect(job.items.single.ingredientId, 'ing-9');
      expect(job.items.single.expiryDate, DateTime(2026, 9, 5, 23, 59, 59));
      expect(job.items.single.isExpiryWarn, isTrue); // confidence < 0.8
    },
  );

  test(
    'scanReceipt maps backend InvoiceExtractionResponse with line items',
    () async {
      when(
        () => api.postMultipart(
          ApiPaths.extractionOcrInvoice,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).thenAnswer(
        (_) async => {
          'request_id': '00000000-0000-0000-0000-000000000002',
          'status': 'SUCCEEDED',
          'provider': 'MOCK_OCR',
          'raw_text': 'Mock OCR invoice output',
          'fields': {
            'line_items': [
              {
                'name': 'Whole Milk',
                'master_ingredient_id': 'ing-9',
                'quantity': 2.0,
                'unit': 'LITER',
                'unit_price': 35000.0,
                'total_price': 70000.0,
              },
              {
                'name': 'Bread',
                'quantity': 1.0,
                'unit': 'PIECE',
                'unit_price': 15000.0,
                'total_price': 15000.0,
              },
            ],
            'total_amount': 85000.0,
            'currency': 'VND',
            'invoice_date': '2026-08-30',
            'vendor_name': 'Mock Grocery Store',
          },
          'confidence': {'line_items': 0.82},
          'warnings': <String>[],
          'persisted': false,
        },
      );

      final job = rightOrFail(await repo.scanReceipt('/tmp/r.jpg'));
      expect(job.type, ScanType.receipt);
      expect(job.storeName, 'Mock Grocery Store');
      expect(job.items, hasLength(2));
      expect(job.items.map((i) => i.name), ['Whole Milk', 'Bread']);
      expect(job.items.first.unit, MeasurementUnit.liter);
      expect(job.items.first.priceVnd, 35000);
      expect(job.items.first.ingredientId, 'ing-9');
      expect(job.items.last.ingredientId, isNull);
      expect(job.items.last.unit, MeasurementUnit.piece);
    },
  );

  test(
    'scanFridge preserves visible counts and requires unknowns to be edited',
    () async {
      when(
        () => api.postMultipart(
          ApiPaths.extractionPhotoIngredients,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).thenAnswer(
        (_) async => {
          'request_id': 'photo-1',
          'status': 'PARTIAL',
          'provider': 'SWEEP_FOOD_AI',
          'raw_text': '',
          'fields': {
            'line_items': [
              {
                'name': 'Trứng gà',
                'raw_name': 'trứng gà',
                'master_ingredient_id': 'egg-id',
                'category': 'Trứng',
                'quantity': 6,
                'unit': 'PIECE',
                'confidence': 'HIGH',
                'note': null,
              },
              {
                'name': 'Sữa',
                'master_ingredient_id': 'milk-id',
                'quantity': 2,
                'unit': 'PACK',
              },
              {'name': 'Rau', 'quantity': null, 'unit': null},
              {'name': 'Thịt', 'quantity': 5, 'unit': 'KG'},
              {'name': 'Hành', 'quantity': 2, 'unit': 'TON'},
            ],
          },
          'confidence': <String, dynamic>{},
          'warnings': ['LOW_CONFIDENCE_ITEMS'],
          'persisted': false,
        },
      );

      final job = rightOrFail(await repo.scanFridge('/tmp/fridge.jpg'));
      expect(job.type, ScanType.fridge);
      expect(job.status, ScanStatus.completed);
      expect(job.sourcePath, '/tmp/fridge.jpg');
      expect(job.items, hasLength(5));
      expect(job.items[0].quantity, 6);
      expect(job.items[0].unit, MeasurementUnit.piece);
      expect(job.items[0].ingredientId, 'egg-id');
      expect(job.items[0].expiryDate, isNull);
      expect(job.items[1].quantity, 2);
      expect(job.items[1].unit, MeasurementUnit.pack);
      expect(job.items[2].quantity, 0);
      expect(job.items[2].isValid, isFalse);
      expect(job.items[3].quantity, 5);
      expect(job.items[3].unit, MeasurementUnit.kilogram);
      expect(job.items[3].isValid, isTrue);
      expect(job.items[4].quantity, 0);
      expect(job.items[4].isValid, isFalse);
      verify(
        () => api.postMultipart(
          ApiPaths.extractionPhotoIngredients,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).called(1);
    },
  );

  test(
    'scanFridge sends explicit image/png MIME type and parses ingredient photo response',
    () async {
      when(
        () => api.postMultipart(
          ApiPaths.extractionPhotoIngredients,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).thenAnswer(
        (_) async => {
          'request_id': 'b43a80cf-84ab-409e-b1cf-192055c42296',
          'status': 'SUCCEEDED',
          'provider': 'SWEEP_FOOD_AI',
          'raw_text': '',
          'fields': {
            'line_items': [
              {
                'name': 'Nấm mỡ (Nấm tây)',
                'raw_name': 'nấm mỡ',
                'master_ingredient_id': '7ac7978a-9a18-58e7-9e7b-10d5e569b8ad',
                'category': 'Rau, quả, củ dùng làm rau',
                'quantity': null,
                'unit': null,
                'confidence': 'HIGH',
                'note': 'trong hộp thủy tinh ngăn trên giữa',
              },
              {
                'name': '',
                'raw_name': 'cà chua bi',
                'master_ingredient_id': '5f12fc66-fa2f-5dd4-98fe-fa0daed4537a',
                'category': 'Rau, quả, củ dùng làm rau',
                'quantity': null,
                'unit': null,
                'confidence': 'LOW',
                'note': '   ',
              },
            ],
          },
          'confidence': <String, dynamic>{},
          'warnings': <String>[],
          'persisted': false,
        },
      );

      final job = rightOrFail(await repo.scanFridge('/tmp/tidy_11.png'));

      verify(
        () => api.postMultipart(
          ApiPaths.extractionPhotoIngredients,
          fields: const <String, dynamic>{},
          files: const [
            (
              field: 'file',
              path: '/tmp/tidy_11.png',
              filename: null,
              contentType: 'image/png',
            ),
          ],
          receiveTimeout: const Duration(seconds: 75),
        ),
      ).called(1);
      expect(job.id, 'b43a80cf-84ab-409e-b1cf-192055c42296');
      expect(job.type, ScanType.fridge);
      expect(job.status, ScanStatus.completed);
      expect(job.items, hasLength(2));
      expect(job.items[0].name, 'Nấm mỡ (Nấm tây)');
      expect(job.items[0].ingredientId, '7ac7978a-9a18-58e7-9e7b-10d5e569b8ad');
      expect(job.items[0].category, 'Rau, quả, củ dùng làm rau');
      expect(job.items[0].quantity, 0);
      expect(job.items[0].unit, MeasurementUnit.piece);
      expect(job.items[0].photoConfidence, 'HIGH');
      expect(job.items[0].photoNote, 'trong hộp thủy tinh ngăn trên giữa');
      expect(job.items[0].priceVnd, isNull);
      expect(job.items[1].name, 'cà chua bi');
      expect(job.items[1].photoConfidence, 'LOW');
      expect(job.items[1].photoNote, isNull);
    },
  );

  test(
    'mock fridge extraction fails instead of inventing detections',
    () async {
      await expectLater(
        fixtures.MockApiClient().postMultipart(
          ApiPaths.extractionPhotoIngredients,
        ),
        throwsA(isA<MockFixtureException>()),
      );
    },
  );

  test('lookupBarcode maps BarcodeExtractionResponse to ScanJob', () async {
    when(
      () => api.post(ApiPaths.extractionBarcode('8934567890123')),
    ).thenAnswer(
      (_) async => {
        'request_id': '00000000-0000-0000-0000-000000000003',
        'status': 'SUCCEEDED',
        'provider': 'MOCK_BARCODE',
        'raw_text': 'Product found for barcode 8934567890123',
        'fields': {
          'barcode': '8934567890123',
          'product_name': 'Whole Milk',
          'brand': 'Dairy Farm',
          'category': 'Dairy',
          'ingredient_name': 'Whole Milk',
          'quantity': 1.0,
          'unit': 'LITER',
          'expires_at': null,
          'price': 35000.0,
          'currency': 'VND',
        },
        'confidence': {'product_name': 0.90},
        'warnings': <String>[],
        'persisted': false,
      },
    );

    final job = rightOrFail(await repo.lookupBarcode('8934567890123'));
    expect(job.items, hasLength(1));
    expect(job.items.single.name, 'Sữa tươi nguyên kem');
    expect(job.items.single.category, 'Sữa và chế phẩm từ sữa');
    expect(job.rawText, 'Product found for barcode 8934567890123');
    expect(job.items.single.quantity, 1.0);
    expect(job.items.single.unit, MeasurementUnit.liter);
    expect(job.items.single.priceVnd, 35000);
  });

  test('scanVoice returns a Failure (Left) when the client throws', () async {
    when(
      () => api.postMultipart(
        ApiPaths.extractionAsr,
        fields: any(named: 'fields'),
        files: any(named: 'files'),
        receiveTimeout: any(named: 'receiveTimeout'),
      ),
    ).thenThrow(Exception('boom'));

    final result = await repo.scanVoice(transcript: 'test');

    expect(result.isLeft(), isTrue);
    result.match(
      (f) => expect(f, isA<Failure>()),
      (_) => fail('expected Left'),
    );
  });

  test(
    'scanVoice uploads recorded WAV with the backend-supported MIME type',
    () async {
      when(
        () => api.postMultipart(
          ApiPaths.extractionAsr,
          fields: any(named: 'fields'),
          files: any(named: 'files'),
          receiveTimeout: any(named: 'receiveTimeout'),
        ),
      ).thenAnswer(
        (_) async => {
          'request_id': '00000000-0000-0000-0000-000000000004',
          'status': 'SUCCEEDED',
          'provider': 'SWEEP_FOOD_AI',
          'raw_text': 'hai tram gam thit bo',
          'fields': {
            'ingredient_name': 'Thịt bò',
            'quantity': 200.0,
            'unit': 'GRAM',
          },
          'confidence': {'ingredient_name': 0.9},
          'warnings': <String>[],
        },
      );

      final result = await repo.scanVoice(audioPath: '/tmp/voice.wav');

      expect(result.isRight(), isTrue);
      verify(
        () => api.postMultipart(
          ApiPaths.extractionAsr,
          fields: const <String, dynamic>{},
          files: const [
            (
              field: 'file',
              path: '/tmp/voice.wav',
              filename: null,
              contentType: 'audio/wav',
            ),
          ],
          receiveTimeout: const Duration(seconds: 75),
        ),
      ).called(1);
    },
  );

  test('scanVoice recovers every clause omitted by the ASR envelope', () async {
    when(
      () => api.postMultipart(
        ApiPaths.extractionAsr,
        fields: any(named: 'fields'),
        files: any(named: 'files'),
        receiveTimeout: any(named: 'receiveTimeout'),
      ),
    ).thenAnswer(
      (_) async => {
        'request_id': '00000000-0000-0000-0000-000000000005',
        'status': 'PARTIAL',
        'provider': 'SWEEP_FOOD_AI',
        'raw_text': '2 lạng thịt bò, 1 bó cải bó xôi, 3 quả trứng',
        'fields': {
          'ingredient_name': 'Thịt bò',
          'quantity': 200.0,
          'unit': 'GRAM',
        },
        'confidence': {'ingredient_name': 0.9},
        'warnings': ['ADDITIONAL_ITEMS_OMITTED'],
      },
    );

    final names = ['Thịt bò', 'Cải bó xôi', 'Trứng gà'];
    final quantities = [200.0, 300.0, 150.0];
    var call = 0;
    when(
      () => api.post(ApiPaths.extractionText, body: any(named: 'body')),
    ).thenAnswer((_) async {
      final index = call++;
      return {
        'request_id': 'text-$index',
        'status': 'SUCCEEDED',
        'provider': 'SWEEP_FOOD_AI',
        'raw_text': names[index],
        'fields': {
          'ingredient_name': names[index],
          'quantity': quantities[index],
          'unit': 'GRAM',
        },
        'confidence': {'ingredient_name': 0.9},
        'warnings': <String>[],
      };
    });

    final job = rightOrFail(await repo.scanVoice(audioPath: '/tmp/voice.wav'));

    expect(job.items.map((item) => item.name), names);
    expect(job.items.map((item) => item.quantity), quantities);
    verify(
      () => api.post(ApiPaths.extractionText, body: any(named: 'body')),
    ).called(3);
  });
}
