import '../../kernel/local_date.dart';

/// What the device knows about its sync with the server, per user (FR-013, one row in `sync_state`).
final class SyncState {
  const SyncState({
    this.cursor = 0,
    this.lastSyncAt,
    this.historyFrom,
    this.historyComplete = false,
    this.fullPullPending = false,
    this.initialPullDone = false,
    this.failedCount = 0,
  });

  /// The server cursor of the last page pulled and applied (`server_seq`).
  final int cursor;

  /// When a full cycle (push then pull) last succeeded.
  final DateTime? lastSyncAt;

  /// The oldest day whose diary entries are all on the device, as far as the first pull and the
  /// backfill got. Null until the first pull is done.
  final LocalDate? historyFrom;

  /// Every day of the account is on the device: `historyFrom` is not a limit any more.
  final bool historyComplete;

  /// After the update to M6: the first pull takes everything, without a date window, and then sets
  /// [historyComplete] (D-77).
  final bool fullPullPending;

  /// The first pull of this account on this device has finished.
  final bool initialPullDone;

  /// Changes the server refused in the last cycle that pushed anything, and the phone dropped.
  final int failedCount;

  SyncState copyWith({
    int? cursor,
    DateTime? lastSyncAt,
    LocalDate? historyFrom,
    bool? historyComplete,
    bool? fullPullPending,
    bool? initialPullDone,
    int? failedCount,
  }) => SyncState(
    cursor: cursor ?? this.cursor,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    historyFrom: historyFrom ?? this.historyFrom,
    historyComplete: historyComplete ?? this.historyComplete,
    fullPullPending: fullPullPending ?? this.fullPullPending,
    initialPullDone: initialPullDone ?? this.initialPullDone,
    failedCount: failedCount ?? this.failedCount,
  );

  @override
  bool operator ==(Object other) =>
      other is SyncState &&
      other.cursor == cursor &&
      other.lastSyncAt == lastSyncAt &&
      other.historyFrom == historyFrom &&
      other.historyComplete == historyComplete &&
      other.fullPullPending == fullPullPending &&
      other.initialPullDone == initialPullDone &&
      other.failedCount == failedCount;

  @override
  int get hashCode => Object.hash(
    cursor,
    lastSyncAt,
    historyFrom,
    historyComplete,
    fullPullPending,
    initialPullDone,
    failedCount,
  );

  @override
  String toString() =>
      'SyncState(cursor: $cursor, lastSyncAt: $lastSyncAt, historyFrom: $historyFrom, '
      'historyComplete: $historyComplete, fullPullPending: $fullPullPending, '
      'initialPullDone: $initialPullDone, failedCount: $failedCount)';
}
