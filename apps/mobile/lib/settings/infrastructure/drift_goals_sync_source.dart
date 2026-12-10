import 'package:drift/drift.dart';

import '../../gen/models/sync_settings.dart';
import '../../sync/sync.dart';
import '../domain/goals.dart';
import 'local_goals_table.drift.dart';

/// The goals of one user as a [SyncSource] (BR-003, FR-013): one record, with the constant key
/// `settings`. A pending row goes to the server as `SyncSettings` JSON; goals from the server are
/// validated and written as not pending. Every query filters by `user_id` (BR-001).
class DriftGoalsSyncSource implements SyncSource {
  DriftGoalsSyncSource(this._db, this._userId) : _table = $LocalGoalsTable(_db);

  /// The key of the one goals record (the contract's `settings` key).
  static const recordKey = 'settings';

  final GeneratedDatabase _db;
  final String _userId;
  final $LocalGoalsTable _table;

  @override
  String get collection => 'settings';

  Expression<bool> _pending($LocalGoalsTable t) =>
      t.userId.equals(_userId) & t.pending.equals(true);

  @override
  Stream<int> watchPendingCount() {
    final count = _table.userId.count();
    final query = _db.selectOnly(_table)
      ..addColumns([count])
      ..where(_pending(_table));
    return query.watchSingle().map((row) => row.read(count) ?? 0);
  }

  @override
  Future<List<SyncRecord>> pending(int limit) async {
    if (limit < 1) return const [];
    final row = await (_db.select(_table)..where(_pending)).getSingleOrNull();
    if (row == null) return const [];
    return [
      SyncRecord(
        key: recordKey,
        updatedAt: row.updatedAt.toUtc(),
        json: SyncSettings(
          goalKcal: row.goalKcal,
          goalProteinG: row.goalProteinG,
          goalFatG: row.goalFatG,
          goalCarbsG: row.goalCarbsG,
          updatedAt: row.updatedAt.toUtc(),
        ).toJson(),
      ),
    ];
  }

  @override
  Future<Set<String>> pendingKeys() async {
    final row = await (_db.select(_table)..where(_pending)).getSingleOrNull();
    return {if (row != null) recordKey};
  }

  @override
  String? keyOf(Map<String, Object?> json) =>
      _parse(json) == null ? null : recordKey;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) async {
    if (key != recordKey) return;
    await (_db.update(_table)..where(
          (t) => t.userId.equals(_userId) & t.updatedAt.equals(updatedAt),
        ))
        .write(const LocalGoalsCompanion(pending: Value(false)));
  }

  @override
  Future<void> applyRemote(Map<String, Object?> json) async {
    final wire = _parse(json);
    if (wire == null) return;
    await _db
        .into(_table)
        .insertOnConflictUpdate(
          LocalGoalsCompanion.insert(
            userId: _userId,
            goalKcal: wire.goalKcal,
            goalProteinG: wire.goalProteinG,
            goalFatG: wire.goalFatG,
            goalCarbsG: wire.goalCarbsG,
            updatedAt: Value(wire.updatedAt.toUtc()),
            pending: const Value(false),
          ),
        );
  }

  /// The server refused the goals and has none of its own: they are dropped and the user sets them again.
  @override
  Future<void> discard(String key) => clear();

  @override
  Future<void> clear() async {
    await (_db.delete(_table)..where((t) => t.userId.equals(_userId))).go();
  }

  /// Valid remote goals, or null. The input is untrusted: the contract's shape and the ranges of BR-003.
  static SyncSettings? _parse(Map<String, Object?> json) {
    final SyncSettings wire;
    try {
      wire = SyncSettings.fromJson(json);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
    return switch (validateGoals({
      GoalField.kcal: '${wire.goalKcal}',
      GoalField.protein: '${wire.goalProteinG}',
      GoalField.fat: '${wire.goalFatG}',
      GoalField.carbs: '${wire.goalCarbsG}',
    })) {
      ValidGoals() => wire,
      InvalidGoals() => null,
    };
  }
}
