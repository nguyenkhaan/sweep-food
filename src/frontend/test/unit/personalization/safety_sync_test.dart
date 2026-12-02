import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/error/app_exception.dart';
import 'package:sweepfood/core/network/api_paths.dart';
import 'package:sweepfood/core/network/mock_api_client.dart';
import 'package:sweepfood/features/personalization/presentation/controllers/safety_sync_controller.dart';
import 'package:sweepfood/shared/domain/nutrition_profile.dart';

void main() {
  test('unchanged normalized safety fields are not written over raw values', () {
    final base = SafetyEditBase('user', {'allergies': ['unknown-legacy-value']});
    final profile = NutritionProfile.fromPreferencesMap(base.preferences);
    expect(changedNutritionPreferences(base, profile), isEmpty);
  });

  test('mock conditional profile compares missing and null and permits replay', () async {
    final api = MockApiClient(latency: Duration.zero);
    Future<dynamic> patch(Map<String, dynamic> base, Map<String, dynamic> value) =>
        api.patch(ApiPaths.conditionalProfile, body: {
          'expected_user_id': 'mock-user-1',
          'expected_preferences': base,
          'preferences': value,
        });
    await patch({}, {'locale': null});
    await patch({}, {'locale': null});
    await expectLater(patch({}, {'locale': 'vi'}),
        throwsA(isA<AppException>().having((e) => e.statusCode, 'status', 409)));
    await expectLater(patch({}, {'allergies': null}),
        throwsA(isA<AppException>().having((e) => e.statusCode, 'status', 422)));
    await expectLater(api.patch(ApiPaths.conditionalProfile, body: {
      'expected_user_id': 'another-user',
      'expected_preferences': {},
      'preferences': {'diet': 'balanced'},
    }), throwsA(isA<AppException>().having((e) => e.statusCode, 'status', 403)));
  });
}
