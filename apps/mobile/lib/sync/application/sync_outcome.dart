import 'sync_api.dart';

/// How a sync step ended.
enum SyncOutcome {
  ok,

  /// No network or a timeout: try again later.
  offline,

  /// The session is over (401): nothing is retried until the user signs in again.
  unauthorized,

  /// The server failed or answered something unexpected.
  failed;

  bool get isOk => this == ok;
}

/// The outcome of a call that did not return a value.
SyncOutcome outcomeOfFailure<T>(ApiResult<T> result) => switch (result) {
  ApiOk() => SyncOutcome.ok,
  ApiOffline() => SyncOutcome.offline,
  ApiUnauthorized() => SyncOutcome.unauthorized,
  ApiFailed() => SyncOutcome.failed,
};
