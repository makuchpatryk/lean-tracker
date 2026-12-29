import 'dart:async';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/auth/auth.dart';
import 'package:lean_tracker/gen/models/session.dart';
import 'package:lean_tracker/kernel/clock.dart';

import 'fake_auth_api.dart';

const _signIn = '/v1/auth/sign-in';
const _signUp = '/v1/auth/sign-up';
const _refresh = '/v1/auth/refresh';
const _exchange = '/v1/auth/exchange';
const _oauthStart = '/v1/auth/oauth/start';
const _reset = '/v1/auth/reset';
const _password = '/v1/auth/password';
const _signOut = '/v1/auth/sign-out';

const _callbackUrl = 'app.test://auth-callback';

final _now = DateTime.utc(2026, 12, 29, 12);

class _FixedClock implements Clock {
  @override
  DateTime now() => _now;
}

void main() {
  const store = AuthSessionStore();
  final email = Email.tryParse('user@example.com')!;
  final password = Password.tryParse('password')!;

  late FakeAuthApi server;
  late StreamController<Uri> links;
  late List<Uri> opened;
  late ApiAuthGateway gateway;
  late List<AuthStatus> statuses;
  late List<AuthFailure> linkFailures;
  late int accountGone;

  Map<String, Object?> valid({
    String accessToken = 'access-1',
    String userId = 'user-1',
    String reauthMethod = 'password',
  }) => sessionJson(
    accessToken: accessToken,
    userId: userId,
    reauthMethod: reauthMethod,
    expiresAt: _now.add(const Duration(hours: 1)),
  );

  /// Starts a gateway on a phone that holds [stored], and waits until it is restored.
  Future<void> start({
    Map<String, Object?>? stored,
    Duration reauthTimeout = const Duration(seconds: 5),
  }) async {
    if (stored != null) await store.write(Session.fromJson(stored));
    gateway = ApiAuthGateway(
      dio: server.dio(),
      store: store,
      openPage: (page) async {
        opened.add(page);
        return true;
      },
      callbackUrl: _callbackUrl,
      links: links.stream,
      clock: _FixedClock(),
      reauthTimeout: reauthTimeout,
    );
    statuses = [];
    linkFailures = [];
    accountGone = 0;
    gateway.status.listen(statuses.add);
    gateway.linkFailures.listen(linkFailures.add);
    gateway.accountGone.listen((_) => accountGone++);
    addTearDown(gateway.dispose);
    await pumpEventQueue();
    statuses.clear();
  }

  /// The link of a finished flow comes back to the app.
  Future<void> openLink([String query = '?code=c1&state=s1']) async {
    links.add(Uri.parse('$_callbackUrl$query'));
    await pumpEventQueue();
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    server = FakeAuthApi();
    links = StreamController<Uri>();
    opened = [];
    addTearDown(links.close);
  });

  group('start', () {
    test(
      'a stored session signs the user in without a call (FR-001)',
      () async {
        await start(stored: valid());

        expect(gateway.current, AuthStatus.signedIn);
        expect(gateway.currentUserId, 'user-1');
        expect(await gateway.accessToken(), 'access-1');
        expect(server.requests, isEmpty);
      },
    );

    test('no stored session is signed out', () async {
      await start();

      expect(gateway.current, AuthStatus.signedOut);
      expect(await gateway.accessToken(), isNull);
    });
  });

  group('refresh', () {
    final ending = sessionJson(
      expiresAt: _now.add(const Duration(seconds: 20)),
    );
    final ended = sessionJson(
      expiresAt: _now.subtract(const Duration(minutes: 1)),
    );

    test(
      'calls at the same time share one refresh and keep the new session',
      () async {
        final gate = Completer<void>();
        server.on(
          _refresh,
          200,
          body: valid(accessToken: 'access-2'),
          gate: gate.future,
        );
        await start(stored: ended);

        final tokens = Future.wait([
          for (var i = 0; i < 3; i++) gateway.accessToken(),
        ]);
        gate.complete();

        expect(await tokens, ['access-2', 'access-2', 'access-2']);
        expect(server.to(_refresh).single.body, {'refresh_token': 'refresh-1'});
        expect((await store.read())?.accessToken, 'access-2');
        expect(statuses, isEmpty);
      },
    );

    test('without a network the user stays signed in (analysis Q8)', () async {
      server.offline(_refresh);
      await start(stored: ended);

      expect(await gateway.accessToken(), isNull);
      expect(gateway.currentUserId, 'user-1');
      expect(await store.read(), isNotNull);
      expect(statuses, isEmpty);
    });

    test(
      'a token that has not ended yet is used when the API is down',
      () async {
        server.fail(_refresh, 503, 'AUTH_UNAVAILABLE');
        await start(stored: ending);

        expect(await gateway.accessToken(), 'access-1');
      },
    );

    test('a refusal of the API signs the user out', () async {
      server.fail(_refresh, 401, 'UNAUTHORIZED');
      await start(stored: ended);

      expect(await gateway.accessToken(), isNull);
      await pumpEventQueue();
      expect(statuses, [AuthStatus.signedOut]);
      expect(gateway.currentUserId, isNull);
      expect(await store.read(), isNull);
    });

    test('a 401 that is not from the API keeps the session', () async {
      server.on(_refresh, 401, body: {'login': 'hotel wifi'});
      await start(stored: ended);

      expect(await gateway.accessToken(), isNull);
      expect(gateway.currentUserId, 'user-1');
    });

    test(
      'a deleted user is reported and stays known until the app signs out (FR-016)',
      () async {
        server.fail(_refresh, 401, 'ACCOUNT_DELETED');
        await start(stored: ended);

        expect(await gateway.accessToken(), isNull);
        await pumpEventQueue();
        expect(accountGone, 1);
        expect(gateway.currentUserId, 'user-1');
      },
    );

    test('a sign-out during a refresh wins', () async {
      final gate = Completer<void>();
      server.on(_refresh, 200, body: valid(), gate: gate.future);
      await start(stored: ended);

      final token = gateway.accessToken();
      await gateway.signOut();
      gate.complete();

      expect(await token, isNull);
      expect(gateway.currentUserId, isNull);
      expect(await store.read(), isNull);
    });
  });

  group('email and password', () {
    test('sign-in keeps the session', () async {
      server.on(_signIn, 200, body: valid());
      await start();

      expect(await gateway.signIn(email, password), isA<AuthOk>());
      await pumpEventQueue();
      expect(statuses, [AuthStatus.signedIn]);
      expect((await store.read())?.userId, 'user-1');
      expect(server.to(_signIn).single.body, {
        'email': 'user@example.com',
        'password': 'password',
      });
    });

    test('contract codes become failures (AD5)', () async {
      await start();
      for (final (status, code, failure) in [
        (401, 'WRONG_CREDENTIALS', isA<WrongCredentials>()),
        (403, 'EMAIL_NOT_CONFIRMED', isA<EmailNotConfirmed>()),
        (409, 'EMAIL_ALREADY_REGISTERED', isA<EmailAlreadyRegistered>()),
        (503, 'AUTH_UNAVAILABLE', isA<NoConnection>()),
        (429, 'RATE_LIMITED', isA<UnknownAuthFailure>()),
        (400, 'VALIDATION_ERROR', isA<UnknownAuthFailure>()),
        (500, 'INTERNAL_ERROR', isA<UnknownAuthFailure>()),
      ]) {
        server.fail(_signIn, status, code);

        final result = await gateway.signIn(email, password);

        expect((result as AuthError).failure, failure, reason: code);
      }
      server.offline(_signIn);
      final offline = await gateway.signIn(email, password);
      expect((offline as AuthError).failure, isA<NoConnection>());
      expect(statuses, isEmpty);
    });

    test('sign-up waits for the confirmation email', () async {
      server.on(_signUp, 200, body: <String, Object?>{});
      await start();

      expect(await gateway.signUp(email, password), isA<AuthOk>());
      await pumpEventQueue();
      expect(statuses, [AuthStatus.awaitingConfirmation]);
      expect(
        server.to(_signUp).single.body['device_key'],
        await store.deviceKey(),
      );
    });

    test('a reset request sends the device key', () async {
      server.on(_reset, 202);
      await start();

      expect(await gateway.requestPasswordReset(email), isA<AuthOk>());
      expect(server.to(_reset).single.body, {
        'email': 'user@example.com',
        'device_key': await store.deviceKey(),
      });
    });
  });

  group('links', () {
    test('a sign-in link signs the user in', () async {
      server
        ..on(_oauthStart, 200, body: {'url': 'https://auth.test/authorize'})
        ..on(_exchange, 200, body: {'session': valid(), 'flow': 'signin'});
      await start();

      expect(
        await gateway.signInWithProvider(SocialProvider.google),
        isA<AuthOk>(),
      );
      expect(opened, [Uri.parse('https://auth.test/authorize')]);
      await openLink();

      expect(statuses, [AuthStatus.signedIn]);
      final deviceKey = await store.deviceKey();
      expect(server.to(_oauthStart).single.body, {
        'provider': 'google',
        'purpose': 'signin',
        'device_key': deviceKey,
      });
      expect(server.to(_exchange).single.body, {
        'code': 'c1',
        'state': 's1',
        'device_key': deviceKey,
      });
    });

    test('a reset link leads to the new password, then signs in', () async {
      server
        ..on(_exchange, 200, body: {'session': valid(), 'flow': 'recovery'})
        ..on(_password, 204);
      await start();

      await openLink();
      expect(statuses, [AuthStatus.recovering]);

      expect(await gateway.setNewPassword(password), isA<AuthOk>());
      await pumpEventQueue();
      expect(statuses, [AuthStatus.recovering, AuthStatus.signedIn]);
      expect(server.to(_password).single.authorization, 'Bearer access-1');
    });

    test(
      'a link that does not work is reported and signs nobody out',
      () async {
        server.fail(_exchange, 400, 'AUTH_CODE_INVALID');
        await start(stored: valid());

        await openLink();
        await openLink('?error=access_denied');

        expect(linkFailures, [
          isA<UnknownAuthFailure>(),
          isA<SocialSignInFailed>(),
        ]);
        expect(statuses, isEmpty);
        expect(gateway.currentUserId, 'user-1');
      },
    );

    test('another link of the app is ignored', () async {
      await start();

      links.add(Uri.parse('app.test://other?code=c1&state=s1'));
      await pumpEventQueue();

      expect(server.requests, isEmpty);
      expect(linkFailures, isEmpty);
    });

    test(
      'a link of another user shows a sign-out in between (BR-001)',
      () async {
        server.on(
          _exchange,
          200,
          body: {
            'session': valid(userId: 'user-2'),
            'flow': 'signup',
          },
        );
        await start(stored: valid());

        await openLink();

        expect(statuses, [AuthStatus.signedOut, AuthStatus.signedIn]);
        expect(gateway.currentUserId, 'user-2');
      },
    );
  });

  group('re-authentication (FR-016)', () {
    test('the password of the same account takes the new session', () async {
      server.on(_signIn, 200, body: valid(accessToken: 'access-2'));
      await start(stored: valid());

      expect(await gateway.reauthenticate(password), isA<AuthOk>());
      expect(await gateway.accessToken(), 'access-2');
      expect(statuses, isEmpty);
    });

    test('another account signs out and is not kept', () async {
      server.on(_signIn, 200, body: valid(userId: 'user-2'));
      await start(stored: valid());

      final result = await gateway.reauthenticate(password);

      expect((result as AuthError).failure, isA<NotYourAccount>());
      await pumpEventQueue();
      expect(statuses, [AuthStatus.signedOut]);
      expect(await store.read(), isNull);
    });

    test('the provider link of the re-authentication completes it', () async {
      server
        ..on(_oauthStart, 200, body: {'url': 'https://auth.test/authorize'})
        ..on(
          _exchange,
          200,
          body: {
            'session': valid(accessToken: 'access-2'),
            'flow': 'reauth',
          },
        );
      await start(stored: valid(reauthMethod: 'google'));
      expect(gateway.reauthMethod, ReauthMethod.google);

      final result = gateway.reauthenticateWithProvider(SocialProvider.google);
      await pumpEventQueue();
      await openLink();

      expect(await result, isA<AuthOk>());
      expect(server.to(_oauthStart).single.body['purpose'], 'reauth');
      expect(await gateway.accessToken(), 'access-2');
    });

    test('an ordinary sign-in link does not complete it', () async {
      server
        ..on(_oauthStart, 200, body: {'url': 'https://auth.test/authorize'})
        ..on(_exchange, 200, body: {'session': valid(), 'flow': 'signin'});
      await start(
        stored: valid(),
        reauthTimeout: const Duration(milliseconds: 50),
      );

      final result = gateway.reauthenticateWithProvider(SocialProvider.google);
      await pumpEventQueue();
      await openLink();

      expect((await result as AuthError).failure, isA<ReauthTimedOut>());
    });

    test('a cancelled browser sign-in ends the wait', () async {
      server.on(_oauthStart, 200, body: {'url': 'https://auth.test/authorize'});
      await start(stored: valid());

      final result = gateway.reauthenticateWithProvider(SocialProvider.apple);
      await pumpEventQueue();
      await openLink('?error=access_denied');

      expect((await result as AuthError).failure, isA<SocialSignInFailed>());
      expect(linkFailures, isEmpty);
    });
  });

  group('sign-out', () {
    test('ends the session and tells the API with its token', () async {
      server.on(_signOut, 204);
      await start(stored: valid());

      expect(await gateway.signOut(), isA<AuthOk>());
      await pumpEventQueue();

      expect(statuses, [AuthStatus.signedOut]);
      expect(await store.read(), isNull);
      expect(server.to(_signOut).single.authorization, 'Bearer access-1');
    });

    test('works without a network', () async {
      server.offline(_signOut);
      await start(stored: valid());

      expect(await gateway.signOut(), isA<AuthOk>());
      expect(gateway.currentUserId, isNull);
    });
  });
}
