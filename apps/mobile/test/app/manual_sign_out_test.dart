import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/manual_sign_out.dart';

void main() {
  late List<String> calls;

  Future<void> run({
    required int unsent,
    bool confirms = true,
    bool wipeFails = false,
  }) => manualSignOut(
    prepare: () async {
      calls.add('prepare');
      return unsent;
    },
    confirm: (n) async {
      calls.add('confirm:$n');
      return confirms;
    },
    wipe: () async {
      calls.add('wipe');
      if (wipeFails) throw StateError('disk');
    },
    signOut: () async => calls.add('signOut'),
  );

  setUp(() => calls = []);

  test(
    'with nothing unsent it syncs, wipes and signs out without asking',
    () async {
      await run(unsent: 0);

      expect(calls, ['prepare', 'wipe', 'signOut']);
    },
  );

  test('with unsent changes it asks before it wipes (FR-013)', () async {
    await run(unsent: 3);

    expect(calls, ['prepare', 'confirm:3', 'wipe', 'signOut']);
  });

  test('cancelling leaves the data and the session alone', () async {
    await run(unsent: 2, confirms: false);

    expect(calls, ['prepare', 'confirm:2']);
  });

  test('a failed wipe ends the flow before the user is signed out', () async {
    await expectLater(run(unsent: 0, wipeFails: true), throwsStateError);

    expect(calls, ['prepare', 'wipe']);
  });
}
