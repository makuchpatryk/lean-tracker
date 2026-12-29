/// The three calls of the sync protocol (FR-013), with plain values for rows (contract JSON), so that
/// `application` knows no generated client. Failures are values, never exceptions (AD5).
abstract interface class SyncApi {
  /// Sends a batch of at most 500 records, by collection.
  Future<ApiResult<PushResponse>> push(
    Map<String, List<Map<String, Object?>>> batch,
  );

  /// One page of changes after [cursor]; [entriesFrom] (an ISO date) limits diary entries to that day
  /// and later.
  Future<ApiResult<PullPage>> pull({required int cursor, String? entriesFrom});

  /// One page of diary entries dated [from]..[to] (ISO dates), newest first.
  Future<ApiResult<EntriesPage>> entries({
    required String from,
    required String to,
    String? after,
  });
}

/// The answer to a call.
sealed class ApiResult<T> {
  const ApiResult();
}

final class ApiOk<T> extends ApiResult<T> {
  const ApiOk(this.value);

  final T value;
}

/// No network, a timeout, or a session that could not be refreshed now.
final class ApiOffline<T> extends ApiResult<T> {
  const ApiOffline();
}

/// The session is over (401 to a request with a token): the user has to sign in again.
final class ApiUnauthorized<T> extends ApiResult<T> {
  const ApiUnauthorized();
}

/// A valid token of a user that no longer exists: the account was deleted, on this phone or another one
/// (FR-016). The phone wipes its local data without asking.
final class ApiAccountDeleted<T> extends ApiResult<T> {
  const ApiAccountDeleted();
}

/// The server answered with an error, or with something that is not the contract.
final class ApiFailed<T> extends ApiResult<T> {
  const ApiFailed();
}

/// A record the server refused. [key] is empty when the server could not read it.
final class Rejection {
  const Rejection({
    required this.collection,
    required this.key,
    required this.code,
  });

  final String collection;
  final String key;
  final String code;
}

/// What the server did with a push: the refused records, and, by collection, the rows for which it kept
/// or changed its own version (lost conflict, refusal of an existing row, clamped time).
final class PushResponse {
  const PushResponse({required this.rejected, required this.versions});

  final List<Rejection> rejected;
  final Map<String, List<Map<String, Object?>>> versions;
}

/// A page of changes in cursor order.
final class PullPage {
  const PullPage({
    required this.changes,
    required this.nextCursor,
    required this.hasMore,
  });

  final Map<String, List<Map<String, Object?>>> changes;
  final int nextCursor;
  final bool hasMore;
}

/// A page of diary entries of a date range. [nextAfter] is the keyset of the next page, null on the
/// last one; [hasOlder] says that entries dated before the range exist.
final class EntriesPage {
  const EntriesPage({
    required this.items,
    required this.nextAfter,
    required this.hasOlder,
  });

  final List<Map<String, Object?>> items;
  final String? nextAfter;
  final bool hasOlder;
}
