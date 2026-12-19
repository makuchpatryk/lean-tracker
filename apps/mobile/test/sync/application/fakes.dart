import 'dart:async';

import 'package:lean_tracker/kernel/clock.dart';
import 'package:lean_tracker/kernel/local_date.dart';
import 'package:lean_tracker/sync/application/sync_api.dart';
import 'package:lean_tracker/sync/application/sync_scheduler.dart';
import 'package:lean_tracker/sync/application/sync_source.dart';
import 'package:lean_tracker/sync/application/sync_state_store.dart';
import 'package:lean_tracker/sync/domain/sync_state.dart';

typedef Json = Map<String, Object?>;

class FixedClock implements Clock {
  FixedClock(this.value);

  DateTime value;

  @override
  DateTime now() => value;
}

/// An in-memory [SyncSource]. A row is `{key, at, note}` JSON; [applied] and [discarded] record what the
/// cycle did to it.
class FakeSource implements SyncSource {
  FakeSource(this.collection);

  @override
  final String collection;

  final rows = <String, FakeRow>{};
  final applied = <Json>[];
  final discarded = <String>[];
  final synced = <String>[];
  var cleared = false;
  final _counts = StreamController<int>.broadcast();

  /// A local change by the user.
  void edit(String key, DateTime at, {String note = ''}) {
    rows[key] = FakeRow(at, {'key': key, 'note': note}, pending: true);
    _counts.add(pendingNow);
  }

  int get pendingNow => rows.values.where((r) => r.pending).length;

  @override
  Stream<int> watchPendingCount() async* {
    yield pendingNow;
    yield* _counts.stream;
  }

  @override
  Future<List<SyncRecord>> pending(int limit) async {
    final pending = rows.entries.where((e) => e.value.pending).toList()
      ..sort((a, b) => a.value.updatedAt.compareTo(b.value.updatedAt));
    return [
      for (final e in pending.take(limit))
        SyncRecord(
          key: e.key,
          updatedAt: e.value.updatedAt,
          json: e.value.json,
        ),
    ];
  }

  @override
  Future<Set<String>> pendingKeys() async => {
    for (final e in rows.entries)
      if (e.value.pending) e.key,
  };

  @override
  String? keyOf(Json json) => json['key'] as String?;

  @override
  Future<void> markSynced(String key, DateTime updatedAt) async {
    synced.add(key);
    final row = rows[key];
    if (row != null && row.updatedAt == updatedAt) row.pending = false;
    _counts.add(pendingNow);
  }

  @override
  Future<void> applyRemote(Json json) async {
    applied.add(json);
    final key = json['key']! as String;
    rows[key] = FakeRow(
      DateTime.parse(json['at'] as String? ?? '2000-01-01T00:00:00Z'),
      json,
      pending: false,
    );
  }

  @override
  Future<void> discard(String key) async {
    discarded.add(key);
    rows.remove(key);
    _counts.add(pendingNow);
  }

  @override
  Future<void> clear() async {
    cleared = true;
    rows.clear();
    _counts.add(0);
  }
}

class FakeRow {
  FakeRow(this.updatedAt, this.json, {required this.pending});

  final DateTime updatedAt;
  final Json json;
  bool pending;
}

/// A row as the server sends it.
Json remote(String key, {String at = '2026-12-01T10:00:00Z'}) => {
  'key': key,
  'at': at,
};

/// A scriptable [SyncApi]. Defaults: push accepts everything, pull and entries return empty pages.
class FakeApi implements SyncApi {
  final pushes = <Map<String, List<Json>>>[];
  final pulls = <({int cursor, String? entriesFrom})>[];
  final entryCalls = <({String from, String to, String? after})>[];

  Future<ApiResult<PushResponse>> Function(Map<String, List<Json>> batch)?
  onPush;
  Future<ApiResult<PullPage>> Function(int cursor, String? entriesFrom)? onPull;
  Future<ApiResult<EntriesPage>> Function(
    String from,
    String to,
    String? after,
  )?
  onEntries;

  @override
  Future<ApiResult<PushResponse>> push(Map<String, List<Json>> batch) {
    pushes.add(batch);
    return onPush?.call(batch) ??
        Future.value(const ApiOk(PushResponse(rejected: [], versions: {})));
  }

  @override
  Future<ApiResult<PullPage>> pull({required int cursor, String? entriesFrom}) {
    pulls.add((cursor: cursor, entriesFrom: entriesFrom));
    return onPull?.call(cursor, entriesFrom) ??
        Future.value(
          ApiOk(
            PullPage(changes: const {}, nextCursor: cursor, hasMore: false),
          ),
        );
  }

  @override
  Future<ApiResult<EntriesPage>> entries({
    required String from,
    required String to,
    String? after,
  }) {
    entryCalls.add((from: from, to: to, after: after));
    return onEntries?.call(from, to, after) ??
        Future.value(
          const ApiOk(EntriesPage(items: [], nextAfter: null, hasOlder: false)),
        );
  }
}

class FakeStateStore implements SyncStateStore {
  FakeStateStore([this.state = const SyncState()]);

  SyncState state;
  final fetched = <LocalDate>{};
  final saves = <SyncState>[];
  var cleared = false;
  var transactions = 0;
  final _changes = StreamController<SyncState>.broadcast();

  @override
  Future<SyncState> load() async => state;

  @override
  Future<void> save(SyncState value) async {
    state = value;
    saves.add(value);
    _changes.add(value);
  }

  /// No await between the read and the write, so it is atomic like the database transaction.
  @override
  Future<void> update(SyncState Function(SyncState state) change) =>
      save(change(state));

  @override
  Stream<SyncState> watch() async* {
    yield state;
    yield* _changes.stream;
  }

  @override
  Future<Set<LocalDate>> fetchedDays(LocalDate from, LocalDate to) async => {
    for (final d in fetched)
      if (d.compareTo(from) >= 0 && d.compareTo(to) <= 0) d,
  };

  @override
  Future<void> addFetchedDays(LocalDate from, LocalDate to) async {
    for (var d = from; d.compareTo(to) <= 0; d = d.addDays(1)) {
      fetched.add(d);
    }
  }

  @override
  Future<T> atomically<T>(Future<T> Function() action) {
    transactions++;
    return action();
  }

  @override
  Future<void> clear() async {
    cleared = true;
    state = const SyncState();
    fetched.clear();
  }
}

/// Collects what the engine schedules and lets a test fire it.
class FakeScheduler implements SyncScheduler {
  final timers = <FakeTimer>[];

  @override
  SyncTimer schedule(Duration delay, void Function() action) {
    final timer = FakeTimer(delay, action);
    timers.add(timer);
    return timer;
  }

  List<FakeTimer> get active => [
    for (final t in timers)
      if (!t.cancelled && !t.fired) t,
  ];

  /// Fires the oldest active timer.
  void fireNext() => active.first.fire();
}

class FakeTimer implements SyncTimer {
  FakeTimer(this.delay, this._action);

  final Duration delay;
  final void Function() _action;
  var cancelled = false;
  var fired = false;

  void fire() {
    fired = true;
    _action();
  }

  @override
  void cancel() => cancelled = true;
}

/// Lets the microtask queue run, so unawaited futures of the code under test settle.
Future<void> settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}
