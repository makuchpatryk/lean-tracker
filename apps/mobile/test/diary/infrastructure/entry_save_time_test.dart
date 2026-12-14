import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/diary/application/entry_repository.dart';
import 'package:lean_tracker/diary/domain/meal.dart';
import 'package:lean_tracker/diary/infrastructure/drift_entry_repository.dart';
import 'package:lean_tracker/kernel/local_date.dart';

import '../../support/diary_samples.dart';

/// NFR-002: saving an entry locally takes at most 300 ms at p95. This is the timing assertion on the Drift
/// adapter with an in-memory database that already holds a few months of entries; the figure on a real
/// Android 10 / iOS 16 device is measured by hand (deploy.md).
void main() {
  test('saving an entry takes at most 300 ms at p95 (NFR-002)', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repository = DriftEntryRepository(db, 'user-a');
    for (var i = 0; i < 500; i++) {
      await repository.save(
        entryOf(
          id: 'old-$i',
          date: const LocalDate(2026, 9, 1).addDays(i ~/ 5),
          meal: Meal.defaults[i % Meal.defaults.length],
        ),
      );
    }

    final millis = <int>[];
    for (var i = 0; i < 100; i++) {
      final stopwatch = Stopwatch()..start();
      final result = await repository.save(entryOf(id: 'new-$i'));
      stopwatch.stop();
      expect(result, isA<Saved>());
      millis.add(stopwatch.elapsedMilliseconds);
    }

    millis.sort();
    final p95 = millis[(millis.length * 0.95).ceil() - 1];
    expect(
      p95,
      lessThanOrEqualTo(300),
      reason: 'p95 of ${millis.length} saves',
    );
  });
}
