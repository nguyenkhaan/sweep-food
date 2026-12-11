import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/mock_api_client.dart';

void main() {
  testWidgets('MockApiClient emits personalization_tier and adaptations for health conditions & flexible vegetarian', (tester) async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final client = MockApiClient();

    await client.patch(
      ApiPaths.profile,
      body: {
        'preferences': {
          'diet': 'vegetarian',
          'health_conditions': ['nguoi_tieu_duong', 'nguoi_soi_than'],
        },
      },
    );

    final response = await client.post(
      ApiPaths.recommendations,
      body: {'items': []},
    ) as Map<String, dynamic>;

    final items = response['items'] as List<dynamic>;
    expect(items, isNotEmpty);
    final first = items.first as Map<String, dynamic>;
    expect(first['personalization_tier'], 'ADAPTABLE');
    final adaptations = first['adaptations'] as List<dynamic>;
    expect(adaptations.map((e) => (e as Map)['condition']), containsAll(['an_chay', 'nguoi_tieu_duong', 'nguoi_soi_than']));
  });
}
