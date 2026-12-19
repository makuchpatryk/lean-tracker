import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/auth/auth.dart' show AuthStatus;
import 'package:lean_tracker/auth/infrastructure/supabase_auth_gateway.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _earlier = DateTime.utc(2026, 12, 19, 10);
final _later = DateTime.utc(2026, 12, 19, 10, 5);

User _user({String id = 'user-1', DateTime? lastSignInAt}) => User(
  id: id,
  appMetadata: const {},
  userMetadata: const {},
  aud: 'authenticated',
  createdAt: '2026-12-01T00:00:00Z',
  lastSignInAt: lastSignInAt?.toIso8601String(),
);

AuthState _signedIn(DateTime? lastSignInAt) => AuthState(
  AuthChangeEvent.signedIn,
  Session(
    accessToken: 'token',
    tokenType: 'bearer',
    user: _user(lastSignInAt: lastSignInAt),
  ),
);

/// Only what the gateway's constructor reads; every other member is never called here.
class _FakeGoTrue implements GoTrueClient {
  _FakeGoTrue(this._events);

  final Stream<AuthState> _events;

  @override
  Session? get currentSession => null;

  @override
  Stream<AuthState> get onAuthStateChange => _events;

  @override
  Object? noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('isFreshSignIn', () {
    test('a later sign-in is fresh', () {
      expect(isFreshSignIn(before: _earlier, after: _later), isTrue);
    });

    test('the same or an earlier sign-in is not fresh (a replayed event)', () {
      expect(isFreshSignIn(before: _later, after: _later), isFalse);
      expect(isFreshSignIn(before: _later, after: _earlier), isFalse);
    });

    test('a missing time is never fresh', () {
      expect(isFreshSignIn(before: null, after: _later), isFalse);
      expect(isFreshSignIn(before: _earlier, after: null), isFalse);
    });
  });

  group('waitForFreshSignIn', () {
    test(
      'skips a replayed earlier signedIn and errors, completes on the new one',
      () async {
        final events = StreamController<AuthState>();
        // What the SDK replays to a new listener: the sign-in of this session and an old refresh error.
        events
          ..add(_signedIn(_earlier))
          ..addError(Exception('refresh failed'))
          ..add(const AuthState(AuthChangeEvent.tokenRefreshed, null));
        final waiting = waitForFreshSignIn(
          events.stream,
          before: _earlier,
          timeout: const Duration(seconds: 1),
        );
        events.add(_signedIn(_later));

        final state = await waiting;

        expect(state.session?.user.lastSignInAt, _later.toIso8601String());
        await events.close();
      },
    );

    test('times out when only replayed events come', () async {
      final events = StreamController<AuthState>()..add(_signedIn(_earlier));

      await expectLater(
        waitForFreshSignIn(
          events.stream,
          before: _earlier,
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(isA<TimeoutException>()),
      );
      await events.close();
    });
  });

  test(
    'an error of the auth stream is handled and leaves the status as it is',
    () async {
      final events = StreamController<AuthState>.broadcast();
      final gateway = SupabaseAuthGateway(
        _FakeGoTrue(events.stream),
        'app://callback',
      );

      // Without a handler this error would fail the test as an unhandled zone error.
      events.addError(AuthRetryableFetchException());
      await Future<void>.delayed(Duration.zero);

      expect(gateway.current, AuthStatus.signedOut);
      gateway.dispose();
      await events.close();
    },
  );
}
