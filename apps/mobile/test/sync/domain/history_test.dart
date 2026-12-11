import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/domain/history.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

void main() {
  const today = LocalDate(2026, 12, 10);

  group('initialWindowStart', () {
    test('covers today and the six days before it (BR-004)', () {
      expect(initialWindowStart(today), const LocalDate(2026, 12, 4));
    });

    test('crosses a month and a year boundary', () {
      expect(
        initialWindowStart(const LocalDate(2027, 1, 3)),
        const LocalDate(2026, 12, 28),
      );
    });
  });

  group('isDayLocal', () {
    final window = SyncState(historyFrom: const LocalDate(2026, 12, 4));

    test('a day inside the window is local', () {
      expect(isDayLocal(const LocalDate(2026, 12, 4), window, {}), isTrue);
      expect(isDayLocal(today, window, {}), isTrue);
    });

    test('a day before the window is not local', () {
      expect(isDayLocal(const LocalDate(2026, 12, 3), window, {}), isFalse);
    });

    test('a day fetched on demand is local', () {
      const day = LocalDate(2026, 11, 1);

      expect(isDayLocal(day, window, {day}), isTrue);
    });

    test('with the history complete every day is local', () {
      final complete = window.copyWith(historyComplete: true);

      expect(isDayLocal(const LocalDate(2020, 1, 1), complete, {}), isTrue);
    });

    test('before the first pull nothing is local', () {
      expect(isDayLocal(today, const SyncState(), {}), isFalse);
    });

    test('a fetched day stays local before the first pull', () {
      expect(isDayLocal(today, const SyncState(), {today}), isTrue);
    });
  });

  group('nextHistoryBatch', () {
    test('is the 30 days before historyFrom', () {
      final state = SyncState(historyFrom: const LocalDate(2026, 12, 4));

      expect(
        nextHistoryBatch(state),
        const HistoryBatch(LocalDate(2026, 11, 4), LocalDate(2026, 12, 3)),
      );
    });

    test('moves back batch by batch', () {
      final state = SyncState(historyFrom: const LocalDate(2026, 10, 4));

      expect(
        nextHistoryBatch(state),
        const HistoryBatch(LocalDate(2026, 9, 4), LocalDate(2026, 10, 3)),
      );
    });

    test('is null when the history is complete', () {
      final state = SyncState(
        historyFrom: const LocalDate(2026, 12, 4),
        historyComplete: true,
      );

      expect(nextHistoryBatch(state), isNull);
    });

    test('is null before the first pull has set historyFrom', () {
      expect(nextHistoryBatch(const SyncState()), isNull);
    });

    test('a batch holds exactly 30 days', () {
      final batch = nextHistoryBatch(
        SyncState(historyFrom: const LocalDate(2026, 3, 1)),
      );

      expect(batch, isNotNull);
      var days = 0;
      for (var d = batch!.from; d.compareTo(batch.to) <= 0; d = d.addDays(1)) {
        days++;
      }
      expect(days, historyBatchDays);
    });
  });
}
