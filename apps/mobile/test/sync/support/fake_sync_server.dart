import 'dart:convert';

import 'package:lean_tracker/sync/application/sync_api.dart';

import '../application/fakes.dart' show Json;

/// An in-memory server for the [SyncApi] port, shared by several phones in a test. It keeps the latest
/// record per collection and key, numbers every change with a rising `seq` (the pull cursor) and decides
/// a conflict as the real one does: the later `updated_at` wins, an equal one changes nothing.
class FakeSyncServer implements SyncApi {
  final _records = <String, Map<String, _Stored>>{};
  var _seq = 0;

  /// Every push batch received, in order.
  final pushes = <Map<String, List<Json>>>[];

  /// Every pull cursor asked for, in order.
  final pulls = <int>[];

  /// Puts a record on the server as if another device had pushed it.
  void seed(String collection, Json json) => _store(collection, json);

  /// What the server holds for [key] of [collection], or null.
  Json? stored(String collection, String key) =>
      _records[collection]?[key]?.json;

  @override
  Future<ApiResult<PushResponse>> push(Map<String, List<Json>> batch) async {
    pushes.add(batch);
    final versions = <String, List<Json>>{};
    for (final MapEntry(key: collection, value: rows) in batch.entries) {
      for (final row in rows) {
        final kept = _store(collection, row);
        if (kept != null) (versions[collection] ??= []).add(kept);
      }
    }
    return ApiOk(PushResponse(rejected: const [], versions: versions));
  }

  @override
  Future<ApiResult<PullPage>> pull({
    required int cursor,
    String? entriesFrom,
  }) async {
    pulls.add(cursor);
    final changes = <String, List<Json>>{};
    var last = cursor;
    for (final MapEntry(key: collection, value: rows) in _records.entries) {
      for (final stored in rows.values) {
        if (stored.seq <= cursor) continue;
        if (collection == 'entries' &&
            entriesFrom != null &&
            (stored.json['entry_date']! as String).compareTo(entriesFrom) < 0) {
          continue;
        }
        (changes[collection] ??= []).add(_copy(stored.json));
        if (stored.seq > last) last = stored.seq;
      }
    }
    return ApiOk(PullPage(changes: changes, nextCursor: last, hasMore: false));
  }

  @override
  Future<ApiResult<EntriesPage>> entries({
    required String from,
    required String to,
    String? after,
  }) async {
    final all = [
      for (final stored in _records['entries']?.values ?? const <_Stored>[])
        stored.json,
    ];
    String dateOf(Json json) => json['entry_date']! as String;
    final items = [
      for (final json in all)
        if (dateOf(json).compareTo(from) >= 0 &&
            dateOf(json).compareTo(to) <= 0)
          _copy(json),
    ]..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    return ApiOk(
      EntriesPage(
        items: items,
        nextAfter: null,
        hasOlder: all.any((json) => dateOf(json).compareTo(from) < 0),
      ),
    );
  }

  /// Stores [json] unless the server holds a later one. Returns the server's version when it kept it
  /// (it goes back in `server_versions`), or null when the record was taken or was the same.
  Json? _store(String collection, Json json) {
    final key = _keyOf(collection, json);
    final at = DateTime.parse(json[_timeField(collection)]! as String);
    final rows = _records.putIfAbsent(collection, () => {});
    final current = rows[key];
    if (current != null) {
      if (current.updatedAt.isAfter(at)) return _copy(current.json);
      if (current.updatedAt == at) return null;
    }
    rows[key] = _Stored(++_seq, at, _copy(json));
    return null;
  }

  /// The identity of a record inside its collection: the goals are one row per user, favorites and
  /// recents are identified by their product key.
  static String _keyOf(String collection, Json json) => switch (collection) {
    'settings' => 'goals',
    'favorites' || 'recents' => json['product_key']! as String,
    _ => json['id']! as String,
  };

  static String _timeField(String collection) =>
      collection == 'recents' ? 'last_used_at' : 'updated_at';

  static Json _copy(Json json) =>
      jsonDecode(jsonEncode(json)) as Map<String, Object?>;
}

class _Stored {
  const _Stored(this.seq, this.updatedAt, this.json);

  final int seq;
  final DateTime updatedAt;
  final Json json;
}
