import 'package:drift/drift.dart';

import '../application/entry_repository.dart';
import '../application/meal_repository.dart';
import '../domain/meal.dart';
import 'diary_entries_table.drift.dart';
import 'meals_table.drift.dart';

/// [MealRepository] over the device database. One instance serves one user: every query filters by
/// `user_id` (BR-001). A user with no meal rows gets the five defaults, written with the epoch as their
/// time and not pending: they are what every user starts with, so they are not sent, and any real change
/// (another phone's list, the user's own edit) is newer and wins (FR-013).
class DriftMealRepository implements MealRepository {
  DriftMealRepository(this._db, this._userId)
    : _table = $MealsTable(_db),
      _entries = $DiaryEntriesTable(_db);

  final GeneratedDatabase _db;
  final String _userId;
  final $MealsTable _table;
  final $DiaryEntriesTable _entries;

  static final _epoch = DateTime.utc(1970);

  @override
  Stream<List<UserMeal>> watchMeals() async* {
    await _seedDefaults();
    final query = _liveQuery();
    yield* query.watch().map(_toMeals);
  }

  @override
  Future<List<UserMeal>> meals() async {
    await _seedDefaults();
    return _toMeals(await _liveQuery().get());
  }

  SimpleSelectStatement<$MealsTable, MealRow> _liveQuery() => _db.select(_table)
    ..where((t) => t.userId.equals(_userId) & t.deletedAt.isNull())
    ..orderBy([
      (t) => OrderingTerm.asc(t.position),
      (t) => OrderingTerm.asc(t.id),
    ]);

  /// Rows the user has, deleted ones too: a user who deleted every default still owns their list.
  Future<void> _seedDefaults() async {
    final count = _table.id.count();
    final query = _db.selectOnly(_table)
      ..addColumns([count])
      ..where(_table.userId.equals(_userId));
    final rows = await query.map((row) => row.read(count) ?? 0).getSingle();
    if (rows > 0) return;
    await _db.batch((batch) {
      batch.insertAll(_table, [
        for (final m in defaultUserMeals)
          MealsCompanion.insert(
            id: m.meal.id,
            userId: _userId,
            position: m.position,
            updatedAt: _epoch,
            pending: const Value(false),
          ),
      ], mode: InsertMode.insertOrIgnore);
    });
  }

  @override
  Future<SaveResult> save(List<UserMeal> meals, DateTime now) async {
    try {
      await _db.transaction(() async {
        for (final m in meals) {
          final companion = MealsCompanion.insert(
            id: m.meal.id,
            userId: _userId,
            name: Value(m.name),
            position: m.position,
            updatedAt: now,
            pending: const Value(true),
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
      });
      return const Saved();
    } on Exception {
      // Drift and SQLite errors reach here as wrapped exceptions; none crosses outward (AD5).
      return const SaveFailed();
    }
  }

  @override
  Future<SaveResult> delete({
    required Meal meal,
    required Meal moveTo,
    required DateTime now,
  }) async {
    try {
      await _db.transaction(() async {
        await (_db.update(_entries)..where(
              (t) =>
                  t.userId.equals(_userId) &
                  t.meal.equals(meal.id) &
                  t.deletedAt.isNull(),
            ))
            .write(
              DiaryEntriesCompanion(
                meal: Value(moveTo.id),
                updatedAt: Value(now),
                pending: const Value(true),
              ),
            );
        await (_db.update(
          _table,
        )..where((t) => t.userId.equals(_userId) & t.id.equals(meal.id))).write(
          MealsCompanion(
            updatedAt: Value(now),
            deletedAt: Value(now),
            pending: const Value(true),
          ),
        );
      });
      return const Saved();
    } on Exception {
      return const SaveFailed();
    }
  }

  /// The stored rows as meals. The database is an untrusted boundary: a row with an empty id is skipped.
  List<UserMeal> _toMeals(List<MealRow> rows) => [
    for (final row in rows)
      if (row.id.isNotEmpty)
        UserMeal(meal: Meal(row.id), position: row.position, name: row.name),
  ];
}
