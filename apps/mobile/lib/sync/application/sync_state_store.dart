import '../../kernel/local_date.dart';
import '../domain/sync_state.dart';

/// Where the device keeps its [SyncState] and the days fetched on demand, for the signed-in user.
/// Declared here, implemented in `infrastructure`.
abstract interface class SyncStateStore {
  /// The state; a new [SyncState] when none is saved yet.
  Future<SyncState> load();

  Future<void> save(SyncState state);

  /// Changes the saved state: reads it, applies [change] and writes the result in one database
  /// transaction. Steps that run side by side (a backfill and a push) use this and never a separate
  /// [load] and [save], so none of them writes back a field another one has just changed (R8).
  Future<void> update(SyncState Function(SyncState state) change);

  /// The state, again whenever it changes.
  Stream<SyncState> watch();

  /// The days of [from]..[to] that were fetched on demand.
  Future<Set<LocalDate>> fetchedDays(LocalDate from, LocalDate to);

  Future<void> addFetchedDays(LocalDate from, LocalDate to);

  /// Runs [action] in one database transaction together with the sources' writes, so a page of changes
  /// and its cursor are saved together or not at all.
  Future<T> atomically<T>(Future<T> Function() action);

  /// Forgets the state and the fetched days of the user (sign-out).
  Future<void> clear();
}
