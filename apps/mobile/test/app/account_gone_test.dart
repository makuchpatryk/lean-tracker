import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/account/account.dart';
import 'package:lean_tracker/app/account_gone.dart';
import 'package:lean_tracker/app/local_user_data.dart';
import 'package:lean_tracker/auth/auth.dart';

import '../support/fakes.dart';

/// The server side of the deletion: records the call in [steps], answers [outcome] or throws [error].
class _Api implements AccountApi {
  _Api(this.steps, {this.outcome = ServerDeleteOutcome.deleted, this.error});

  final List<String> steps;
  final ServerDeleteOutcome outcome;
  final Object? error;

  /// When set, the call waits for it: lets a test start a second [AccountGone.handle] meanwhile.
  Completer<void>? gate;

  @override
  Future<ServerDeleteOutcome> deleteAccount() async {
    steps.add('api:delete');
    await gate?.future;
    final failure = error;
    if (failure != null) throw failure;
    return outcome;
  }
}

/// A gateway that also records the sign-out in the shared [steps].
class _Gateway extends FakeAuthGateway {
  _Gateway(this.steps, {super.currentUserId});

  final List<String> steps;

  @override
  Future<AuthResult> signOut() async {
    steps.add('signOut');
    return super.signOut();
  }
}

ProviderContainer _container(List<String> steps, _Api api, _Gateway gateway) {
  final container = ProviderContainer(
    overrides: [
      authGatewayProvider.overrideWithValue(gateway),
      finishAccountDeletionProvider.overrideWithValue(
        FinishAccountDeletion(api),
      ),
      clearLocalUserDataProvider.overrideWithValue(
        () async => steps.add('wipe'),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test(
    'finishes the deletion first, then wipes and signs out (FR-016)',
    () async {
      final steps = <String>[];
      final container = _container(steps, _Api(steps), _Gateway(steps));

      await container.read(accountGoneProvider).handle();

      expect(steps, ['api:delete', 'wipe', 'signOut']);
      expect(container.read(signInNoticeProvider), SignInNotice.accountDeleted);
    },
  );

  test('a failed deletion still wipes and signs out', () async {
    for (final api in [
      (List<String> s) => _Api(s, outcome: ServerDeleteOutcome.failed),
      (List<String> s) => _Api(s, outcome: ServerDeleteOutcome.offline),
      (List<String> s) => _Api(s, error: StateError('boom')),
    ]) {
      final steps = <String>[];
      final container = _container(steps, api(steps), _Gateway(steps));

      await container.read(accountGoneProvider).handle();

      expect(steps, ['api:delete', 'wipe', 'signOut']);
    }
  });

  test('a second call while the first runs does nothing', () async {
    final steps = <String>[];
    final gate = Completer<void>();
    final container = _container(
      steps,
      _Api(steps)..gate = gate,
      _Gateway(steps),
    );
    final accountGone = container.read(accountGoneProvider);

    final first = accountGone.handle();
    await accountGone.handle();
    gate.complete();
    await first;

    expect(steps, ['api:delete', 'wipe', 'signOut']);
  });

  test('nobody signed in: nothing runs', () async {
    final steps = <String>[];
    final container = _container(
      steps,
      _Api(steps),
      _Gateway(steps, currentUserId: null),
    );

    await container.read(accountGoneProvider).handle();

    expect(steps, isEmpty);
  });
}
