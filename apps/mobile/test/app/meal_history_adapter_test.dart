import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/sync_adapters.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/application/backfill_history.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

import '../sync/application/fakes.dart';

void main() {
  late FakeSource entries;
  late FakeApi api;

  BackfillMealHistory history(FakeStateStore store) => BackfillMealHistory(
    store,
    BackfillHistory(sources: [entries], api: api, state: store),
  );

  setUp(() {
    entries = FakeSource('entries');
    api = FakeApi();
  });

  test('a phone with the whole history answers at once (R10)', () async {
    final store = FakeStateStore(const SyncState(historyComplete: true));

    expect(await history(store).ensureComplete(), isTrue);
    expect(api.entryCalls, isEmpty);
  });

  test('a phone with a gap fetches it before it answers (R10)', () async {
    final store = FakeStateStore(
      SyncState(
        initialPullDone: true,
        historyFrom: const LocalDate(2026, 12, 4),
      ),
    );
    api.onEntries = (from, to, after) async =>
        const ApiOk(EntriesPage(items: [], nextAfter: null, hasOlder: false));

    expect(await history(store).ensureComplete(), isTrue);
    expect(store.state.historyComplete, isTrue);
  });

  test('a failed fetch leaves the history incomplete (R10)', () async {
    final store = FakeStateStore(
      SyncState(
        initialPullDone: true,
        historyFrom: const LocalDate(2026, 12, 4),
      ),
    );
    api.onEntries = (from, to, after) async => const ApiOffline();

    expect(await history(store).ensureComplete(), isFalse);
  });

  test('a phone that has not done its first pull cannot tell (R10)', () async {
    final store = FakeStateStore(const SyncState());

    expect(await history(store).ensureComplete(), isFalse);
  });

  test('nobody signed in: nothing can be completed', () async {
    expect(await const SignedOutMealHistory().ensureComplete(), isFalse);
  });
}
