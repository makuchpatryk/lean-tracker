import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/settings/application/goals_repository.dart';
import 'package:lean_tracker/settings/domain/goals.dart';
import 'package:lean_tracker/settings/infrastructure/drift_goals_repository.dart';
import 'package:lean_tracker/settings/infrastructure/local_goals_table.drift.dart';

import '../../support/fakes.dart';

const _goals = Goals(kcal: 2000, protein: 100, fat: 60, carbs: 250);

void main() {
  late AppDatabase db;
  late FakeClock clock;
  late DriftGoalsRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    clock = FakeClock();
    repository = DriftGoalsRepository(db, 'user-a', clock);
  });

  tearDown(() => db.close());

  test('no row means no goals (BP-006)', () async {
    expect(await repository.watch().first, isA<GoalsMissing>());
  });

  test(
    'a saved goal set is found and stamped from the clock, pending',
    () async {
      final result = await repository.save(_goals);

      expect(result, isA<GoalsSaved>());
      expect((await repository.watch().first as GoalsFound).goals, _goals);
      final row = await db.select(db.localGoals).getSingle();
      expect(row.pending, isTrue);
      expect(row.updatedAt.toUtc(), clock.now().toUtc());
    },
  );

  test('saving again replaces the goals and stays one row', () async {
    await repository.save(_goals);
    await repository.save(
      const Goals(kcal: 2500, protein: 120, fat: 70, carbs: 300),
    );

    expect(await db.select(db.localGoals).get(), hasLength(1));
    expect((await repository.watch().first as GoalsFound).goals.kcal, 2500);
  });

  test('an edit of synced goals makes them pending again', () async {
    await repository.save(_goals);
    await (db.update(
      db.localGoals,
    )).write(const LocalGoalsCompanion(pending: Value(false)));

    await repository.save(
      const Goals(kcal: 2100, protein: 100, fat: 60, carbs: 250),
    );

    expect((await db.select(db.localGoals).getSingle()).pending, isTrue);
  });

  test('watch emits again after a save', () async {
    final emissions = expectLater(
      repository.watch().map((load) => load is GoalsFound),
      emitsInOrder([false, true]),
    );
    await pumpEventQueue();

    await repository.save(_goals);

    await emissions;
  });

  test(
    'goals of another user are not seen and not overwritten (BR-001)',
    () async {
      await DriftGoalsRepository(db, 'user-b', clock).save(_goals);

      expect(await repository.watch().first, isA<GoalsMissing>());
      await repository.save(
        const Goals(kcal: 1800, protein: 90, fat: 50, carbs: 200),
      );

      final rows = await db.select(db.localGoals).get();
      expect(rows, hasLength(2));
      expect(rows.firstWhere((r) => r.userId == 'user-b').goalKcal, 2000);
    },
  );

  test(
    'values that break the goal rules read as no goals (untrusted database)',
    () async {
      await db
          .into(db.localGoals)
          .insert(
            LocalGoalsCompanion.insert(
              userId: 'user-a',
              goalKcal: 20,
              goalProteinG: 100,
              goalFatG: 60,
              goalCarbsG: 250,
            ),
          );

      expect(await repository.watch().first, isA<GoalsMissing>());
    },
  );

  test('a database failure is GoalsNotSaved, not an exception (AD5)', () async {
    await db.customStatement('DROP TABLE user_settings');

    expect(await repository.save(_goals), isA<GoalsNotSaved>());
  });
}
