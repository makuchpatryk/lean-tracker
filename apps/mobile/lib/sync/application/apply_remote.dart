import 'sync_source.dart';

/// The collection of diary entries. It is the one `sync` knows by name: `/v1/sync/entries` serves only it.
const entriesCollection = 'entries';

/// Writes rows from the server to their sources, skipping the rows that are pending here: a pending row
/// is the user's newer, unsent change, and the server decides the conflict when it arrives (D-77).
/// Rows that are not valid JSON of their collection are skipped.
Future<void> applyChanges(
  List<SyncSource> sources,
  Map<String, List<Map<String, Object?>>> changes,
) async {
  for (final source in sources) {
    await applyRows(source, changes[source.collection] ?? const []);
  }
}

/// Writes [rows] to [source] unless they are pending there.
Future<void> applyRows(
  SyncSource source,
  List<Map<String, Object?>> rows,
) async {
  if (rows.isEmpty) return;
  final pending = await source.pendingKeys();
  for (final row in rows) {
    final key = source.keyOf(row);
    if (key == null || pending.contains(key)) continue;
    await source.applyRemote(row);
  }
}
