import 'package:drift/drift.dart';

import '../../gen/models/sync_meal.dart';
import '../../kernel/limits/limits.dart';
import '../../sync/sync.dart';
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

  Expression<bool> _pending($MealsTable t) =>
      t.userId.equals(_userId) & t.pending.equals(true);

  @override
  Stream<int> watchPendingCount() {
    final count = _table.id.count();
    final query = _db.selectOnly(_table)
      ..addColumns([count])
      ..where(_pending(_table));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  @override
  Future<List<SyncRecord>> pending(int limit) async {
    final query = _db.select(_table)
      ..where(_pending)
      ..orderBy([
        (t) => OrderingTerm.asc(t.updatedAt),
        (t) => OrderingTerm.asc(t.id),
      ])
      ..limit(limit);
    return [
      for (final row in await query.get())
        SyncRecord(
          key: row.id,
          updatedAt: row.updatedAt.toUtc(),
          json: _toJson(row),
        ),
    ];
  }

  @override
  Future<Set<String>> pendingKeys() async {
    final query = _db.selectOnly(_table)
      ..addColumns([_table.id])
      ..where(_pending(_table));
    return {for (final row in await query.get()) row.read(_table.id)!};
  }

  @override
  String? keyOf(Map<String, Object?> json) => _parse(json)?.id;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) async {
    await (_db.update(_table)..where(
          (t) =>
              t.userId.equals(_userId) &
              t.id.equals(key) &
              t.updatedAt.equals(updatedAt),
        ))
        .write(const MealsCompanion(pending: Value(false)));
  }

  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final wire = _parse(json);
    if (wire == null) return;
    final companion = MealsCompanion.insert(
      id: wire.id,
      userId: _userId,
      name: Value(wire.name?.trim()),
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
  Future<void> discard(String key) async {
    await (_db.delete(
      _table,
    )..where((t) => t.userId.equals(_userId) & t.id.equals(key))).go();
  }

  @override
  Future<void> clear() async {
    await (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go();
  }

  /// The row as contract JSON. Nothing is checked here: a row the server finds invalid comes back
  /// refused and is dropped, instead of staying pending for ever.
  Map<String, Object?> _toJson(MealRow row) => SyncMeal(
    id: row.id,
    name: row.name,
    position: row.position,
    updatedAt: row.updatedAt.toUtc(),
    deletedAt: row.deletedAt?.toUtc(),
  ).toJson();

  /// A valid remote meal, or null. The input is untrusted: the JSON must have the contract's shape, an id
  /// of 1 to 64 characters, a name (when given) of 1 to 40 characters after trimming and a position in range.
  static SyncMeal? _parse(Map<String, Object?> json) {
    final SyncMeal wire;
    try {
      wire = SyncMeal.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    final name = wire.name?.trim();
    final nameOk =
        name == null ||
        (name.runes.length >= Limits.mealNameMin &&
            name.runes.length <= Limits.mealNameMax);
    if (wire.id.runes.length < Limits.mealIdMin ||
        wire.id.runes.length > Limits.mealIdMax ||
        !nameOk ||
        wire.position < Limits.mealPositionMin ||
        wire.position > Limits.mealPositionMax) {
      return null;
    }
    return wire;
  }
}
