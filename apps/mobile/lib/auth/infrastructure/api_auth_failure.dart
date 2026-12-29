import 'package:dio/dio.dart';

import '../../gen/models/error_code.dart';
import '../../network/dio_errors.dart';
import '../domain/auth_failure.dart';

/// The contract's error code in the answer of [error], or null when the answer is not the contract's (no
/// answer, a proxy, a captive portal).
ErrorCode? apiErrorCode(Object error) {
  final body = error is DioException ? error.response?.data : null;
  final code = body is Map ? body['code'] : null;
  return code is String ? ErrorCode.fromJson(code) : null;
}

/// Maps a failed auth call to an [AuthFailure] by its code or status, never by message text (AD5). Too many
/// attempts, a used link and anything else have no text of their own.
AuthFailure mapApiAuthError(Object error) {
  switch (apiErrorCode(error)) {
    case ErrorCode.wrongCredentials:
      return const WrongCredentials();
    case ErrorCode.emailNotConfirmed:
      return const EmailNotConfirmed();
    case ErrorCode.emailAlreadyRegistered:
      return const EmailAlreadyRegistered();
    case ErrorCode.authUnavailable:
      return const NoConnection();
    default:
      return error is DioException && (isOffline(error) || _isGateway(error))
          ? const NoConnection()
          : const UnknownAuthFailure();
  }
}

/// The API itself could not be reached behind its host.
bool _isGateway(DioException error) =>
    const {502, 503, 504}.contains(error.response?.statusCode);
