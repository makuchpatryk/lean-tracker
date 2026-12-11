import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth.dart';
import '../reminders/reminders.dart';
import '../sync/sync.dart';

/// What the phone does when the account it is signed in to was deleted elsewhere (FR-016, analysis Q6):
/// the local data is wiped without a dialog about unsent changes, the reminders are cancelled, the session
/// ends, and the sign-in screen says why. Reached from the gateway (a refresh found no user) and from sync
/// (a 401 with ACCOUNT_DELETED). Only the first call does anything while it runs.
class AccountGone {
  AccountGone(this._ref);

  final Ref _ref;
  bool _running = false;

  Future<void> handle() async {
    final gateway = _ref.read(authGatewayProvider);
    if (_running || gateway.currentUserId == null) return;
    _running = true;
    try {
      _ref
          .read(signInNoticeProvider.notifier)
          .show(SignInNotice.accountDeleted);
      await _ref.read(wipeUserDataProvider).call();
      await _ref.read(clearRemindersProvider)();
      await gateway.signOut();
    } finally {
      _running = false;
    }
  }
}

final accountGoneProvider = Provider<AccountGone>(AccountGone.new);
