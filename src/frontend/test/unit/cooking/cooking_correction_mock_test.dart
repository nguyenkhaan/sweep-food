import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/mock_api_client.dart';
import 'package:sweepfood/features/cooking/data/datasources/cooking_remote_data_source.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('mock correction updates stock once and keeps original history and ledger', () async {
    final api = MockApiClient(latency: Duration.zero);
    final remote = CookingRemoteDataSource(api);
    final before = (await remote.correction('mock-hist-1', 'b3')).toEntity();
    expect(before.original, 200);
    await remote.correct('mock-hist-1', 'b3', 200, 150);
    await remote.correct('mock-hist-1', 'b3', 200, 150);
    final after = (await remote.correction('mock-hist-1', 'b3')).toEntity();
    expect(after.original, 200);
    expect(after.current, 150);
    expect(after.stock, before.stock + 50);
    final history = await api.get(ApiPaths.cookingHistoryDetail('mock-hist-1')) as Map<String, dynamic>;
    final lines = history['consumptions'] as List;
    expect((lines.first as Map)['quantity'], 200);
    final ledger = await api.get(ApiPaths.inventoryLedger, query: {'batch_id': 'b3'}) as Map<String, dynamic>;
    final entries = (ledger['items'] as List).cast<Map<String, dynamic>>();
    final corrections = entries.where((entry) => entry['event_type'] == 'CORRECTION').toList();
    expect(corrections, hasLength(1));
    expect(corrections.single['cooking_session_id'], 'mock-hist-1');
    expect(corrections.single['quantity_delta'], 50);
  });
}
