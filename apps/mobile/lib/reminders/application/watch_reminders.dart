import '../domain/reminder.dart';
import 'ports.dart';

/// The reminders of this phone, earliest first, live.
class WatchReminders {
  const WatchReminders(this._store);

  final ReminderStore _store;

  Stream<List<Reminder>> call() => _store.watch();
}
