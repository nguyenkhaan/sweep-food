import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sweepfood/core/error/error_mapper.dart';
import 'package:sweepfood/core/error/failure.dart';

void main() {
  test('structured 409 detail maps to a conflict without a type error', () {
    final request = RequestOptions(path: '/meal-plans/p/items');
    final error = DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response: Response<Object>(
        requestOptions: request,
        statusCode: 409,
        data: {'detail': {'recipe_id': 'r1', 'decisions': <Object>[]}},
      ),
    );
    expect(mapError(error), isA<ConflictFailure>());
  });
}
