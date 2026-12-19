import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../products/products.dart';
import '../reminders/reminders.dart';
import '../sync/sync.dart';

/// Forgets everything the phone holds for the signed-in user: the synced data and the sync state, the
/// reminders (the next user of the phone starts clean, FR-012) and the cache of Open Food Facts products
/// (BR-001, AD13). Sign-out with wipe, account deletion and "account deleted elsewhere" all run it, so no
/// path can forget one of them.
final clearLocalUserDataProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await ref.read(wipeUserDataProvider).call();
    await ref.read(clearRemindersProvider)();
    await ref.read(offProductCacheProvider).clear();
  },
);
