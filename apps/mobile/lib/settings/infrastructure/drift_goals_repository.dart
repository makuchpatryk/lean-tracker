import 'package:drift/drift.dart';

import '../../kernel/clock.dart';
import '../application/goals_repository.dart';
import '../domain/goals.dart';
import 'local_goals_table.drift.dart';

/// [GoalsRepository] over the device database: the goals are saved here first, with their time and
/// `pending`, and sync carries them on (FR-013). One instance serves one user: every query filters by
/// `user_id` (BR-001).
class DriftGoalsRepository implements GoalsRepository {
  DriftGoalsRepository(this._db, this._userId, this._clock)
    : _table = $LocalGoalsTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final Clock _clock;
  final $LocalGoalsTable _table;

  @override
  Stream<GoalsLoad> watch() {
    final query = _db.select(_table)..where((t) => t.userId.equals(_userId));
    return query.watchSingleOrNull().map(_toLoad);
  }

  @override
  Future<GoalsSave> save(Goals goals) async {
    final companion = LocalGoalsCompanion.insert(
      userId: _userId,
      goalKcal: goals.kcal,
      goalProteinG: goals.protein,
      goalFatG: goals.fat,
      goalCarbsG: goals.carbs,
      updatedAt: Value(_clock.now().toUtc()),
      pending: const Value(true),
    );
    try {
      await _db.into(_table).insertOnConflictUpdate(companion);
      return GoalsSaved(goals);
    } on Exception {
      // Drift and SQLite errors never cross outward (AD5).
      return const GoalsNotSaved();
    }
  }

  /// The stored row as a load. The database is an untrusted boundary: values that fail the goal rules
  /// count as no goals.
  GoalsLoad _toLoad(LocalGoalsRow? row) {
    if (row == null) return const GoalsMissing();
    return switch (validateGoals({
      GoalField.kcal: '${row.goalKcal}',
      GoalField.protein: '${row.goalProteinG}',
      GoalField.fat: '${row.goalFatG}',
      GoalField.carbs: '${row.goalCarbsG}',
    })) {
      ValidGoals(:final goals) => GoalsFound(goals),
      InvalidGoals() => const GoalsMissing(),
    };
  }
}
