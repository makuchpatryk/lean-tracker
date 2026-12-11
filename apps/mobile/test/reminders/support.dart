import 'dart:async';

import 'package:lean_tracker/reminders/reminders.dart';

/// In-memory [ReminderStore] that behaves like the Drift one: sorted, one row per time.
class FakeReminderStore implements ReminderStore {
  final _items = <Reminder>[];
  final _changes = StreamController<List<Reminder>>.broadcast();
  bool failWrites = false;

  List<Reminder> get items => List.unmodifiable(_items..sort());

  @override
  Stream<List<Reminder>> watch() async* {
    yield items;
    yield* _changes.stream;
  }

  @override
  Future<List<Reminder>> all() async => items;

  @override
  Future<bool> add(Reminder reminder) async {
    if (failWrites) return false;
    if (!_items.contains(reminder)) _items.add(reminder);
    _changes.add(items);
    return true;
  }

  @override
  Future<bool> remove(Reminder reminder) async {
    if (failWrites) return false;
    _items.remove(reminder);
    _changes.add(items);
    return true;
  }

  @override
  Future<bool> clear() async {
    if (failWrites) return false;
    _items.clear();
    _changes.add(items);
    return true;
  }
}

/// A [ReminderScheduler] that records what the system would hold.
class FakeReminderScheduler implements ReminderScheduler {
  NotificationPermission current = NotificationPermission.granted;

  /// What a permission request ends with.
  NotificationPermission afterRequest = NotificationPermission.granted;

  List<Reminder> scheduled = [];
  ReminderText? scheduledText;
  int requests = 0;
  int cancels = 0;

  @override
  Future<void> scheduleAll(List<Reminder> reminders, ReminderText text) async {
    scheduled = List.of(reminders);
    scheduledText = text;
  }

  @override
  Future<void> cancelAll() async {
    scheduled = [];
    cancels++;
  }

  @override
  Future<NotificationPermission> permission() async => current;

  @override
  Future<NotificationPermission> requestPermission() async {
    requests++;
    current = afterRequest;
    return current;
  }
}

class FakeReminderTexts implements ReminderTexts {
  ReminderText text = const ReminderText(
    title: 'Lean Tracker',
    body: 'Log your meals',
  );

  @override
  ReminderText current() => text;
}

/// The three collaborators and the use cases built on them.
class RemindersHarness {
  RemindersHarness() {
    reschedule = RescheduleReminders(store, scheduler, texts);
    add = AddReminder(store, scheduler, reschedule);
    remove = RemoveReminder(store, reschedule);
    clear = ClearReminders(store, scheduler);
  }

  final store = FakeReminderStore();
  final scheduler = FakeReminderScheduler();
  final texts = FakeReminderTexts();
  late final RescheduleReminders reschedule;
  late final AddReminder add;
  late final RemoveReminder remove;
  late final ClearReminders clear;
}
