import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/sync/application/sign_out.dart';
import 'package:lean_tracker/sync/application/sync_outcome.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

import 'fakes.dart';

class _Runner implements SyncRunner {
  _Runner(this.onRun);

  final void Function() onRun;
  var runs = 0;

  @override
  Future<SyncOutcome> syncNow() async {
    runs++;
    onRun();
    return SyncOutcome.ok;
  }
}

void main() {
  test('PrepareSignOut runs a cycle and counts what is still unsent', () async {
    final entries = FakeSource('entries')
      ..edit('a', DateTime.utc(2026, 12, 10));
    final products = FakeSource('products')
      ..edit('b', DateTime.utc(2026, 12, 10))
      ..edit('c', DateTime.utc(2026, 12, 10));
    final runner = _Runner(() => entries.rows['a']!.pending = false);

    final unsent = await PrepareSignOut(
      runner: runner,
      sources: [entries, products],
    )();

    expect(runner.runs, 1);
    expect(unsent, 2);
  });

  test('PrepareSignOut reports zero when the cycle sent everything', () async {
    final entries = FakeSource('entries')
      ..edit('a', DateTime.utc(2026, 12, 10));
    final runner = _Runner(() => entries.rows['a']!.pending = false);

    expect(await PrepareSignOut(runner: runner, sources: [entries])(), 0);
  });

  test(
    'WipeUserData clears every source and the sync state in one transaction',
    () async {
      final entries = FakeSource('entries')
        ..edit('a', DateTime.utc(2026, 12, 10));
      final favorites = FakeSource('favorites');
      final store = FakeStateStore(
        const SyncState(cursor: 9, initialPullDone: true),
      );

      await WipeUserData(sources: [entries, favorites], state: store)();

      expect(entries.cleared, isTrue);
      expect(favorites.cleared, isTrue);
      expect(store.cleared, isTrue);
      expect(store.state, const SyncState());
      expect(store.transactions, 1);
    },
  );
}
