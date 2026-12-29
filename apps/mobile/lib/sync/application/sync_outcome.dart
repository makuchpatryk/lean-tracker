import 'sync_api.dart';

/// How a sync step ended.
enum SyncOutcome {
  ok,

  /// No network, a timeout, or a session that could not be refreshed now: try again later.
  offline,

  /// The session is over (401 to a request with a token): nothing is retried until the user signs in again.
  unauthorized,

  /// The server failed or answered something unexpected.
  failed,

  /// The account was deleted (FR-016): the local data goes, nothing is retried.
  accountDeleted;

  bool get isOk => this == ok;
}

/// The outcome of a call that did not return a value.
SyncOutcome outcomeOfFailure<T>(ApiResult<T> result) => switch (result) {
  ApiOk() => SyncOutcome.ok,
  ApiOffline() => SyncOutcome.offline,
  ApiUnauthorized() => SyncOutcome.unauthorized,
  ApiAccountDeleted() => SyncOutcome.accountDeleted,
  ApiFailed() => SyncOutcome.failed,
};
