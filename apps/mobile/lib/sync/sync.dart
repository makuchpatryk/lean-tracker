/// Public entry of the sync module (FR-013): the generic push/pull protocol that carries the local rows
/// of the other modules to the server and back. The module imports no feature module; each feature
/// module implements [SyncSource] and `app/` registers the sources (ARCHITECTURE AD4).
library;

export 'application/backfill_history.dart';
export 'application/ensure_days.dart';
export 'application/initial_pull.dart';
export 'application/pull_pages.dart';
export 'application/run_sync_cycle.dart';
export 'application/sign_out.dart';
export 'application/sync_api.dart';
export 'application/sync_engine.dart';
export 'application/sync_outcome.dart';
export 'application/sync_scheduler.dart';
export 'application/sync_source.dart';
export 'application/sync_state_store.dart';
export 'domain/backoff.dart';
export 'domain/history.dart';
export 'domain/sync_state.dart';
export 'infrastructure/api_sync.dart';
export 'infrastructure/decode_or_null.dart';
export 'infrastructure/drift_sync_rows.dart';
export 'infrastructure/drift_sync_state_store.dart';
export 'infrastructure/sync_tables.dart';
export 'infrastructure/timer_scheduler.dart';
export 'presentation/sync_badge.dart';
export 'presentation/sync_providers.dart';
export 'presentation/sync_settings_section.dart';
export 'presentation/unsent_changes_dialog.dart';
