import 'ports.dart';

/// Forgets the reminders of the signed-in user: cancels the notifications and deletes the times. Runs
/// on sign-out and when the account is deleted, so the next user of the phone starts clean (FR-012,
/// FR-016). Reminders are not synced: after signing in again they are set up anew.
class ClearReminders {
  const ClearReminders(this._store, this._scheduler);

  final ReminderStore _store;
  final ReminderScheduler _scheduler;

  Future<void> call() async {
    await _scheduler.cancelAll();
    await _store.clear();
  }
}
