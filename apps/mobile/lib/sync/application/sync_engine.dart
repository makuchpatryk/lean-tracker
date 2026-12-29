import 'dart:async';

import '../domain/backoff.dart';
import 'backfill_history.dart';
import 'run_sync_cycle.dart';
import 'sign_out.dart';
import 'sync_outcome.dart';
import 'sync_scheduler.dart';
import 'sync_source.dart';

/// What the engine is doing, for the indicator and the Settings section.
final class SyncStatus {
  const SyncStatus({this.syncing = false, this.problem});

  /// A cycle is running.
  final bool syncing;

  /// Why the last cycle did not finish, or null when it did (or none has run yet).
  final SyncOutcome? problem;

  @override
  bool operator ==(Object other) =>
      other is SyncStatus &&
      other.syncing == syncing &&
      other.problem == problem;

  @override
  int get hashCode => Object.hash(syncing, problem);
}

/// Decides when to sync (FR-013): a push about a second after the number of pending changes changes, a
/// full cycle at start, on resume and on "Sync now", and a retry with a growing wait (2 to 20 s) after a
/// cycle that failed, only while the app is in the foreground. One cycle runs at a time; a request made
/// meanwhile joins it. After a 401 to a request with a token it stops retrying: nothing
/// helps until the user signs in again. A request that had no token is retried like an offline one.
class SyncEngine implements SyncRunner {
  SyncEngine({
    required this._sources,
    required this._cycle,
    required this._backfill,
    required this._scheduler,
    this.pushDebounce = const Duration(seconds: 1),
  });

  /// How long to wait after a change of the pending count before pushing.
  final Duration pushDebounce;

  final List<SyncSource> _sources;
  final RunSyncCycle _cycle;
  final BackfillHistory _backfill;
  final SyncScheduler _scheduler;

  final _statusController = StreamController<SyncStatus>.broadcast();
  final _pendingController = StreamController<int>.broadcast();
  final _subscriptions = <StreamSubscription<int>>[];
  late final List<int> _counts = List.filled(_sources.length, 0);

  SyncStatus _status = const SyncStatus();
  int _pending = 0;
  int _failures = 0;
  bool _foreground = true;
  bool _stopped = false;
  bool _disposed = false;
  bool _pushAgain = false;
  Future<SyncOutcome>? _inFlight;
  Future<void>? _backfilling;
  SyncTimer? _debounce;
  SyncTimer? _retry;

  /// The current status, and its changes.
  SyncStatus get currentStatus => _status;
  Stream<SyncStatus> get status => _statusController.stream;

  /// The number of changes not yet sent, and its changes.
  int get currentPending => _pending;
  Stream<int> get pendingCount => _pendingController.stream;

  /// Starts watching the pending changes and runs the first cycle.
  void start() {
    for (var i = 0; i < _sources.length; i++) {
      _subscriptions.add(
        _sources[i].watchPendingCount().listen((count) {
          _counts[i] = count;
          _onCountsChanged();
        }),
      );
    }
    unawaited(_runFull());
  }

  /// A full cycle now ("Sync now", sign-out). Joins the cycle that is running.
  @override
  Future<SyncOutcome> syncNow() => _runFull();

  /// The app went to the background or came back. Coming back runs a cycle; going away stops retries.
  void setForeground({required bool foreground}) {
    if (_disposed || _foreground == foreground) return;
    _foreground = foreground;
    if (!foreground) {
      _retry?.cancel();
      _retry = null;
      return;
    }
    if (!_stopped) unawaited(_runFull());
  }

  /// Stops everything: no timer fires and no stream is listened to after this.
  Future<void> dispose() async {
    _disposed = true;
    _debounce?.cancel();
    _retry?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _statusController.close();
    await _pendingController.close();
  }

  void _onCountsChanged() {
    final total = _counts.fold(0, (a, b) => a + b);
    if (total == _pending) return;
    _pending = total;
    if (!_pendingController.isClosed) _pendingController.add(total);
    if (total > 0 && !_stopped && !_disposed) {
      _debounce?.cancel();
      _debounce = _scheduler.schedule(pushDebounce, () {
        _debounce = null;
        unawaited(_pushPending());
      });
    }
  }

  Future<SyncOutcome> _runFull() {
    final running = _inFlight;
    if (running != null) return running;
    return _begin(_cycle.call, full: true);
  }

  Future<void> _pushPending() async {
    if (_inFlight != null) {
      _pushAgain = true;
      return;
    }
    await _begin(_cycle.push, full: false);
  }

  Future<SyncOutcome> _begin(
    Future<SyncOutcome> Function() run, {
    required bool full,
  }) {
    _retry?.cancel();
    _retry = null;
    _setStatus(const SyncStatus(syncing: true));
    final future = _finish(run, full: full);
    _inFlight = future;
    return future;
  }

  Future<SyncOutcome> _finish(
    Future<SyncOutcome> Function() run, {
    required bool full,
  }) async {
    SyncOutcome outcome;
    try {
      outcome = await run();
    } on Object {
      // A bug or a storage error must not leave the engine stuck "syncing".
      outcome = SyncOutcome.failed;
    }
    _inFlight = null;
    if (_disposed) return outcome;
    _setStatus(SyncStatus(problem: outcome.isOk ? null : outcome));
    if (outcome.isOk) {
      _failures = 0;
      if (full) _startBackfill();
    } else if (outcome == SyncOutcome.unauthorized ||
        outcome == SyncOutcome.accountDeleted) {
      _stopped = true;
    } else {
      _scheduleRetry();
    }
    if (_pushAgain && !_stopped) {
      _pushAgain = false;
      unawaited(_pushPending());
    }
    return outcome;
  }

  void _scheduleRetry() {
    if (!_foreground || _retry != null) return;
    final delay = backoffDelay(_failures++);
    _retry = _scheduler.schedule(delay, () {
      _retry = null;
      if (!_disposed && _foreground && !_stopped) unawaited(_runFull());
    });
  }

  void _startBackfill() {
    if (_backfilling != null) return;
    _backfilling = _runBackfill();
  }

  /// A backfill that breaks (a storage error) ends like a failed cycle: a retry, and the next full cycle
  /// may start it again. It never leaves [_backfilling] set or an error unhandled (R7).
  Future<void> _runBackfill() async {
    SyncOutcome outcome;
    try {
      outcome = await _backfill(isCancelled: () => _disposed);
    } on Object {
      outcome = SyncOutcome.failed;
    }
    _backfilling = null;
    final stops =
        outcome == SyncOutcome.unauthorized ||
        outcome == SyncOutcome.accountDeleted;
    if (!_disposed && !outcome.isOk && !stops) _scheduleRetry();
    if (stops) _stopped = true;
  }

  void _setStatus(SyncStatus status) {
    if (status == _status) return;
    _status = status;
    if (!_statusController.isClosed) _statusController.add(status);
  }
}
