import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/auth/infrastructure/auth_session_store.dart';
import 'package:lean_tracker/gen/models/session.dart';

import 'fake_auth_api.dart';

void main() {
  const store = AuthSessionStore();
  const storage = FlutterSecureStorage();
  final expiresAt = DateTime.utc(2026, 12, 29, 12);

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('a written session is read back', () async {
    await store.write(
      Session.fromJson(sessionJson(expiresAt: expiresAt, email: null)),
    );

    final session = await store.read();

    expect(session?.accessToken, 'access-1');
    expect(session?.refreshToken, 'refresh-1');
    expect(session?.expiresAt, expiresAt);
    expect(session?.userId, 'user-1');
    expect(session?.email, isNull);
  });

  test('a cleared session is gone', () async {
    await store.write(Session.fromJson(sessionJson(expiresAt: expiresAt)));

    await store.clear();

    expect(await store.read(), isNull);
  });

  test('the session of the old SDK is not used and is deleted', () async {
    FlutterSecureStorage.setMockInitialValues({
      'lean_tracker_supabase_session': '{"access_token":"old"}',
    });

    expect(await store.read(), isNull);
    expect(await storage.readAll(), isEmpty);
  });

  test('a stored value that is not a session reads as none', () async {
    for (final broken in ['not json', '{}', '[]']) {
      FlutterSecureStorage.setMockInitialValues({
        'lean_tracker_session': broken,
      });

      expect(await store.read(), isNull, reason: broken);
    }
  });

  test(
    'the device key is made once, is long enough and survives a sign-out',
    () async {
      final key = await store.deviceKey();
      await store.clear();

      expect(key.length, inInclusiveRange(32, 128));
      expect(await store.deviceKey(), key);
    },
  );
}
