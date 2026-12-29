import 'package:dio/dio.dart';

import '../auth/auth.dart';
import '../network/missing_token.dart';

/// Dio for the auth gateway: no token and no reaction to an answer, because the gateway handles both. The
/// API waits up to 10 s for the auth provider, so this waits a little longer. Bodies are not logged.
Dio createAuthDio({required String baseUrl}) => Dio(
  BaseOptions(
    baseUrl: baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 15),
  ),
);

/// Dio for the generated API client: 10 s timeouts and the user's access token as a Bearer header
/// (NFR-004). The auth gateway keeps the token fresh; a request it has none for is marked, so a 401 to it
/// is not taken for the end of the session. Requests and bodies are not logged.
///
/// The API answers 401 ACCOUNT_DELETED on any route once the account was deleted elsewhere (FR-016).
/// [onAccountDeleted] runs for each such answer, whichever module made the call, and the error still
/// reaches the caller. Nothing retries or refreshes the token on a 401, so it cannot loop.
Dio createApiDio(
  AuthGateway gateway, {
  required String baseUrl,
  required void Function() onAccountDeleted,
}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await gateway.accessToken();
        if (token == null) {
          markWithoutToken(options);
        } else {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
      onError: (error, handler) {
        if (isAccountDeleted(error.response)) onAccountDeleted();
        handler.next(error);
      },
    ),
  );
  return dio;
}

/// Whether [response] is the contract's 401 ACCOUNT_DELETED. Only the status and the error code are
/// read, never the message (AD5).
bool isAccountDeleted(Response<Object?>? response) {
  final body = response?.data;
  return response?.statusCode == 401 &&
      body is Map &&
      body['code'] == 'ACCOUNT_DELETED';
}
