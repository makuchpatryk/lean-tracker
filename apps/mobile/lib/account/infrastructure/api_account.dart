import 'package:dio/dio.dart';

import '../../gen/account/account_client.dart';
import '../application/ports.dart';
import '../domain/account_result.dart';

/// [AccountApi] over the generated client. A call that failed becomes a value, never an exception (AD5):
/// no network or a timeout is offline, everything else is failed. Nothing of the body is logged.
class ApiAccount implements AccountApi {
  const ApiAccount(this._client);

  final AccountClient _client;

  @override
  Future<ServerDeleteOutcome> deleteAccount() async {
    try {
      await _client.deleteAccount();
      return ServerDeleteOutcome.deleted;
    } on DioException catch (e) {
      return switch (e.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.connectionError => ServerDeleteOutcome.offline,
        _ => ServerDeleteOutcome.failed,
      };
    }
  }
}
