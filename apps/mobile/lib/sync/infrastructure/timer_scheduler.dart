import 'dart:async';

import '../application/sync_scheduler.dart';

/// [SyncScheduler] over `dart:async` timers.
class TimerScheduler implements SyncScheduler {
  const TimerScheduler();

  @override
  SyncTimer schedule(Duration delay, void Function() action) =>
      _Timer(Timer(delay, action));
}

class _Timer implements SyncTimer {
  const _Timer(this._timer);

  final Timer _timer;

  @override
  void cancel() => _timer.cancel();
}
