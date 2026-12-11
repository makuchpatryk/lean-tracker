import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/account/account.dart';

/// Records the order of the steps, so the tests can show what ran and what did not.
class Steps {
  final calls = <String>[];
}

class FakeReauth implements Reauthenticator {
  FakeReauth(this.steps, {this.outcome = ReauthOutcome.ok});

  final Steps steps;
  final ReauthOutcome outcome;

  @override
  Future<ReauthKind?> kind() async => ReauthKind.password;

  @override
  Future<ReauthOutcome> withPassword(String password) async {
    steps.calls.add('reauth:password');
    return outcome;
  }

  @override
  Future<ReauthOutcome> withProvider(ReauthKind kind) async {
    steps.calls.add('reauth:${kind.name}');
    return outcome;
  }
}

class FakeApi implements AccountApi {
  FakeApi(this.steps, {this.outcome = ServerDeleteOutcome.deleted});

  final Steps steps;
  final ServerDeleteOutcome outcome;

  @override
  Future<ServerDeleteOutcome> deleteAccount() async {
    steps.calls.add('api:delete');
    return outcome;
  }
}

class FakeCleaner implements LocalDataCleaner {
  FakeCleaner(this.steps);

  final Steps steps;

  @override
  Future<void> wipe() async => steps.calls.add('local:wipe');
}

class FakeSession implements LocalSession {
  FakeSession(this.steps);

  final Steps steps;

  @override
  Future<void> end() async => steps.calls.add('local:signOut');
}

DeleteAccount useCase(
  Steps steps, {
  ReauthOutcome reauth = ReauthOutcome.ok,
  ServerDeleteOutcome server = ServerDeleteOutcome.deleted,
}) => DeleteAccount(
  reauth: FakeReauth(steps, outcome: reauth),
  api: FakeApi(steps, outcome: server),
  cleaner: FakeCleaner(steps),
  session: FakeSession(steps),
);

void main() {
  test(
    're-authenticates, deletes on the server, then wipes and signs out (FR-016)',
    () async {
      final steps = Steps();

      final result = await useCase(steps).withPassword('secret');

      expect(result, DeleteAccountResult.deleted);
      expect(steps.calls, [
        'reauth:password',
        'api:delete',
        'local:wipe',
        'local:signOut',
      ]);
    },
  );

  test(
    'a wrong password stops before the server and keeps everything (FR-016)',
    () async {
      final steps = Steps();

      final result = await useCase(
        steps,
        reauth: ReauthOutcome.wrongPassword,
      ).withPassword('x');

      expect(result, DeleteAccountResult.wrongPassword);
      expect(steps.calls, ['reauth:password']);
    },
  );

  test('another account stops before the server (BR-016)', () async {
    final steps = Steps();

    final result = await useCase(
      steps,
      reauth: ReauthOutcome.wrongAccount,
    ).withProvider(ReauthKind.google);

    expect(result, DeleteAccountResult.wrongAccount);
    expect(steps.calls, ['reauth:google']);
  });

  test('a cancelled re-authentication deletes nothing', () async {
    final steps = Steps();

    final result = await useCase(
      steps,
      reauth: ReauthOutcome.cancelled,
    ).withProvider(ReauthKind.apple);

    expect(result, DeleteAccountResult.cancelled);
    expect(steps.calls, ['reauth:apple']);
  });

  test(
    'a failed server call keeps the local data and does not sign out',
    () async {
      final steps = Steps();

      final result = await useCase(
        steps,
        server: ServerDeleteOutcome.failed,
      ).withPassword('secret');

      expect(result, DeleteAccountResult.failed);
      expect(steps.calls, ['reauth:password', 'api:delete']);
    },
  );

  test('no connection keeps the local data and says offline', () async {
    final steps = Steps();

    final result = await useCase(
      steps,
      server: ServerDeleteOutcome.offline,
    ).withPassword('secret');

    expect(result, DeleteAccountResult.offline);
    expect(steps.calls, ['reauth:password', 'api:delete']);
  });
}
