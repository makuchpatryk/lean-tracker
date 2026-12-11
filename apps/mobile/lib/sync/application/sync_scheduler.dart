/// Runs an action after a delay. Injected so the engine's debounce and backoff can be tested without
/// waiting.
abstract interface class SyncScheduler {
  SyncTimer schedule(Duration delay, void Function() action);
}

/// A scheduled action that can be cancelled.
abstract interface class SyncTimer {
  void cancel();
}
