import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/settings/domain/goals.dart';
import 'package:lean_tracker/settings/infrastructure/drift_goals_repository.dart';
import 'package:lean_tracker/settings/infrastructure/drift_goals_sync_source.dart';

import '../../support/fakes.dart';

const _goals = Goals(kcal: 2000, protein: 100, fat: 60, carbs: 250);

Map<String, Object?> remoteGoals({
  int kcal = 2200,
  String updatedAt = '2026-12-10T12:00:00.000Z',
}) => {
  'goal_kcal': kcal,
  'goal_protein_g': 110,
  'goal_fat_g': 65,
  'goal_carbs_g': 260,
  'updated_at': updatedAt,
};

void main() {
  late AppDatabase db;
  late DriftGoalsRepository repository;
  late DriftGoalsSyncSource source;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = DriftGoalsRepository(db, 'user-a', FakeClock());
    source = DriftGoalsSyncSource(db, 'user-a');
  });

  tearDown(() => db.close());

  test('is the settings collection with the constant key', () {
    expect(source.collection, 'settings');
    expect(DriftGoalsSyncSource.recordKey, 'settings');
  });

  test('nothing is pending before the user saves goals', () async {
    expect(await source.pending(10), isEmpty);
    expect(await source.pendingKeys(), isEmpty);
    expect(await source.watchPendingCount().first, 0);
  });

  test('saved goals are one pending record as contract JSON', () async {
    await repository.save(_goals);

    final record = (await source.pending(10)).single;

    expect(record.key, 'settings');
    expect(record.json['goal_kcal'], 2000);
    expect(record.json['goal_protein_g'], 100);
    expect(record.json['goal_fat_g'], 60);
    expect(record.json['goal_carbs_g'], 250);
    expect(record.json['updated_at'], isA<String>());
    expect(record.updatedAt.isUtc, isTrue);
    expect(await source.pendingKeys(), {'settings'});
    expect(await source.watchPendingCount().first, 1);
  });

  test('markSynced clears pending only for the stamp that was sent', () async {
    await repository.save(_goals);
    final sent = (await source.pending(10)).single;

    await source.markSynced(
      'settings',
      sent.updatedAt.add(const Duration(seconds: 5)),
    );
    expect(await source.pendingKeys(), {'settings'});

    await source.markSynced('settings', sent.updatedAt);
    expect(await source.pendingKeys(), isEmpty);
  });

  test('applyRemote writes valid goals as not pending', () async {
    await source.applyRemote(remoteGoals());

    final row = await db.select(db.localGoals).getSingle();
    expect(row.goalKcal, 2200);
    expect(row.pending, isFalse);
    expect(row.updatedAt.toUtc(), DateTime.utc(2026, 12, 10, 12));
    expect(await source.pendingKeys(), isEmpty);
  });

  test('applyRemote replaces earlier goals', () async {
    await repository.save(_goals);
    await source.markSynced(
      'settings',
      (await source.pending(1)).single.updatedAt,
    );

    await source.applyRemote(remoteGoals(kcal: 2400));

    expect((await db.select(db.localGoals).getSingle()).goalKcal, 2400);
  });

  test('applyRemote ignores goals outside the ranges (BR-003)', () async {
    await source.applyRemote(remoteGoals(kcal: 499));
    await source.applyRemote({'goal_kcal': 'lots'});
    await source.applyRemote({});

    expect(await db.select(db.localGoals).get(), isEmpty);
  });

  test('keyOf is the constant key for valid goals and null otherwise', () {
    expect(source.keyOf(remoteGoals()), 'settings');
    expect(source.keyOf(remoteGoals(kcal: 10)), isNull);
    expect(source.keyOf({}), isNull);
  });

  test('discard and clear delete the goals of this user only', () async {
    await repository.save(_goals);
    await DriftGoalsRepository(db, 'user-b', FakeClock()).save(_goals);

    await source.discard('settings');

    final rows = await db.select(db.localGoals).get();
    expect([for (final r in rows) r.userId], ['user-b']);
    await DriftGoalsSyncSource(db, 'user-b').clear();
    expect(await db.select(db.localGoals).get(), isEmpty);
  });

  test('goals of another user are not pending for this one (BR-001)', () async {
    await DriftGoalsRepository(db, 'user-b', FakeClock()).save(_goals);

    expect(await source.pending(10), isEmpty);
    expect(await source.pendingKeys(), isEmpty);
  });
}
