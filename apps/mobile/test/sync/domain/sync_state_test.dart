import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

void main() {
  test('a new state has nothing pulled and nothing failed', () {
    const state = SyncState();

    expect(state.cursor, 0);
    expect(state.lastSyncAt, isNull);
    expect(state.historyFrom, isNull);
    expect(state.historyComplete, isFalse);
    expect(state.fullPullPending, isFalse);
    expect(state.initialPullDone, isFalse);
    expect(state.failedCount, 0);
  });

  test('copyWith changes only the given fields', () {
    final base = SyncState(
      cursor: 5,
      historyFrom: const LocalDate(2026, 12, 4),
      failedCount: 2,
    );

    final next = base.copyWith(cursor: 9, initialPullDone: true);

    expect(next.cursor, 9);
    expect(next.initialPullDone, isTrue);
    expect(next.historyFrom, const LocalDate(2026, 12, 4));
    expect(next.failedCount, 2);
  });

  test('equal states are equal and hash alike', () {
    final a = SyncState(cursor: 1, lastSyncAt: DateTime.utc(2026, 12, 10));
    final b = SyncState(cursor: 1, lastSyncAt: DateTime.utc(2026, 12, 10));

    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a == a.copyWith(cursor: 2), isFalse);
  });
}
