import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/network/dio_errors.dart';

bool offline(DioExceptionType type) =>
    isOffline(DioException(requestOptions: RequestOptions(), type: type));

void main() {
  test('no connection and timeouts are offline', () {
    for (final type in [
      DioExceptionType.connectionTimeout,
      DioExceptionType.sendTimeout,
      DioExceptionType.receiveTimeout,
      DioExceptionType.connectionError,
    ]) {
      expect(offline(type), isTrue, reason: '$type');
    }
  });

  test('an answer of the server and a cancellation are not offline', () {
    expect(offline(DioExceptionType.badResponse), isFalse);
    expect(offline(DioExceptionType.cancel), isFalse);
  });
}
