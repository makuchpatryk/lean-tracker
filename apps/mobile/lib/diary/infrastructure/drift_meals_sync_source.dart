import 'package:drift/drift.dart';

import '../../gen/models/sync_meal.dart';
import '../../kernel/limits/limits.dart';
import '../../sync/sync.dart';
import '../domain/meal.dart';
import '../domain/meal_list.dart';
import 'meals_table.drift.dart';

/// The meals of one user as a [SyncSource] (BR-005, FR-013): pending rows go to the server as `SyncMeal`
/// JSON, rows from the server are validated and written as not pending. The key is the meal id. Every
/// query filters by `user_id` (BR-001).
class DriftMealsSyncSource implements SyncSource {
  DriftMealsSyncSource(this._db, this._userId) : _table = $MealsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $MealsTable _table;

  @override
  String get collection => 'meals';

  late final _rows = DriftSyncRows<$MealsTable, MealRow>(
    db: _db,
    table: _table,
    userId: _userId,
    userIdColumn: (t) => t.userId,
    pendingColumn: (t) => t.pending,
    keyColumn: (t) => t.id,
    updatedAtColumn: (t) => t.updatedAt,
  );

  @override
  Stream<int> watchPendingCount() => _rows.watchPendingCount();

  @override
  Future<List<SyncRecord>> pending(int limit) async => [
    for (final row in await _rows.pending(limit))
      SyncRecord(
        key: row.id,
        updatedAt: row.updatedAt.toUtc(),
        json: _toJson(row),
      ),
  ];

  @override
  Future<Set<String>> pendingKeys() => _rows.pendingKeys();

  @override
  String? keyOf(Map<String, Object?> json) => _parse(json)?.wire.id;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) =>
      _rows.markSynced(key, updatedAt);

  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final remote = _parse(json);
    if (remote == null) return;
    final wire = remote.wire;
    final companion = MealsCompanion.insert(
      id: wire.id,
      userId: _userId,
      name: Value(remote.name),
      position: wire.position,
      updatedAt: wire.updatedAt.toUtc(),
      deletedAt: Value(wire.deletedAt?.toUtc()),
      pending: const Value(false),
    );
    await _db
        .into(_table)
        .insert(
          companion,
          onConflict: DoUpdate(
            (_) => companion,
            target: [_table.userId, _table.id],
          ),
        );
  }

  @override
  Future<void> discard(String key) => _rows.delete(key);

  @override
  Future<void> clear() => _rows.clear();

  /// The row as contract JSON. Nothing is checked here: a row the server finds invalid comes back
  /// refused and is dropped, instead of staying pending for ever.
  Map<String, Object?> _toJson(MealRow row) => SyncMeal(
    id: row.id,
    name: row.name,
    position: row.position,
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  ).toJson();

  /// A valid remote meal with its trimmed name, or null. The input is untrusted: the JSON must have the
  /// contract's shape, an id of 1 to 64 characters, a name (when given) of 1 to 40 characters after
  /// trimming and a position in range.
  static ({SyncMeal wire, String? name})? _parse(Map<String, Object?> json) {
    final SyncMeal wire;
    try {
      wire = SyncMeal.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    final rawName = wire.name;
    final name = rawName == null ? null : cleanMealName(rawName);
    if (Meal.tryParse(wire.id) == null ||
        (rawName != null && name == null) ||
        wire.position < Limits.mealPositionMin ||
        wire.position > Limits.mealPositionMax) {
      return null;
    }
    return (wire: wire, name: name);
  }
}
