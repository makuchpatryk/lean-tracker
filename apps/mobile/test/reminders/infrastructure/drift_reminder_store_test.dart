import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/database.dart';
import 'package:lean_tracker/reminders/reminders.dart';

const _eight = Reminder(8 * 60);
const _noon = Reminder(12 * 60);

void main() {
  late AppDatabase db;
  late DriftReminderStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = DriftReminderStore(db, 'user-a');
  });

  tearDown(() => db.close());

  test('a new phone has no reminders (BR-017)', () async {
    expect(await store.all(), isEmpty);
  });

  test('added reminders come back earliest first', () async {
    await store.add(_noon);
    await store.add(_eight);

    expect(await store.all(), [_eight, _noon]);
  });

  test('adding the same time twice keeps one row', () async {
    await store.add(_eight);
    await store.add(_eight);

    expect(await store.all(), [_eight]);
  });

  test('remove deletes only that time', () async {
    await store.add(_eight);
    await store.add(_noon);

    expect(await store.remove(_eight), isTrue);

    expect(await store.all(), [_noon]);
  });

  test('watch follows every change', () async {
    final seen = <List<Reminder>>[];
    final sub = store.watch().listen(seen.add);
    await pumpEventQueue();

    await store.add(_eight);
    await pumpEventQueue();
    await store.clear();
    await pumpEventQueue();
    await sub.cancel();

    expect(seen, [
      <Reminder>[],
      [_eight],
      <Reminder>[],
    ]);
  });

  test('one user never sees or clears the times of another (BR-001)', () async {
    final other = DriftReminderStore(db, 'user-b');
    await store.add(_eight);
    await other.add(_noon);

    expect(await store.all(), [_eight]);
    expect(await other.all(), [_noon]);

    await store.clear();

    expect(await store.all(), isEmpty);
    expect(await other.all(), [_noon]);
  });

  test('a stored value outside 0-1439 is skipped', () async {
    await db.customStatement(
      "INSERT INTO reminders (user_id, minutes_of_day) VALUES ('user-a', 2000)",
    );
    await store.add(_eight);

    expect(await store.all(), [_eight]);
  });
}
