import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/delete_account.dart';

/// The use case of the deletion. `app/` overrides it with the adapters over the API, the identity service
/// and the local database (AD9).
final deleteAccountProvider = Provider<DeleteAccount>(
  (ref) => throw UnimplementedError(
    'Override deleteAccountProvider in the ProviderScope.',
  ),
);
