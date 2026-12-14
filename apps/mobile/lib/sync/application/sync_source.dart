/// One local change waiting for the server: the key that identifies the record inside its collection,
/// the timestamp that decides conflicts and the contract JSON of the row.
final class SyncRecord {
  const SyncRecord({
    required this.key,
    required this.updatedAt,
    required this.json,
  });

  final String key;
  final DateTime updatedAt;
  final Map<String, Object?> json;
}

/// What a module gives `sync` so that its rows travel to the server and back (ARCHITECTURE AD4). The
/// module owns its tables and the JSON mapping; `sync` knows no module. `app/` registers one source
/// per synced collection. A record is `pending` from the moment the user changes it until the server
/// has taken it.
abstract interface class SyncSource {
  /// The name of the collection in the contract: `entries`, `products`, `favorites`, `recents`,
  /// `meals` or `settings`.
  String get collection;

  /// The number of pending rows, again whenever it changes.
  Stream<int> watchPendingCount();

  /// At most [limit] pending rows as contract JSON, oldest change first.
  Future<List<SyncRecord>> pending(int limit);

  /// The keys of all pending rows.
  Future<Set<String>> pendingKeys();

  /// The key of a row in contract JSON, or null when the JSON is not a valid row of this collection.
  String? keyOf(Map<String, Object?> json);

  /// The server took the row: clears `pending`, but only while the row's `updated_at` is still
  /// [updatedAt]. A row edited meanwhile stays pending and goes in the next push.
  Future<void> markSynced(String key, DateTime updatedAt);

  /// Writes a row received from the server (not pending). The input is untrusted: a row that fails
  /// validation is ignored.
  Future<void> applyRemote(Map<String, Object?> json);

  /// The server refused the row and has no version of it: drops the local change.
  Future<void> discard(String key);

  /// Deletes every row of the signed-out user (BR-001).
  Future<void> clear();
}
