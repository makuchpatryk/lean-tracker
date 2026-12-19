import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/delete_account.dart';
import '../application/finish_account_deletion.dart';

/// The use case of the deletion. `app/` overrides it with the adapters over the API, the identity service
/// and the local database (AD9).
final deleteAccountProvider = Provider<DeleteAccount>(
  (ref) => throw UnimplementedError(
    'Override deleteAccountProvider in the ProviderScope.',
  ),
);

/// Finishing a half-done deletion when the API answers `ACCOUNT_DELETED` (FR-016). `app/` overrides it with
/// the adapter over the API (AD9).
final finishAccountDeletionProvider = Provider<FinishAccountDeletion>(
  (ref) => throw UnimplementedError(
    'Override finishAccountDeletionProvider in the ProviderScope.',
  ),
);
