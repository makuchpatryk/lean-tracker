import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/auth/auth.dart';

AuthSettings settingsFor(String provider) => AuthSettings(
  provider: provider,
  url: 'http://10.0.2.2:54321',
  publicKey: 'public-key',
  callbackUrl: 'io.github.makuchpatryk.leantracker://auth-callback',
);

void main() {
  test('AuthProvider.named knows supabase', () {
    expect(AuthProvider.named('supabase'), AuthProvider.supabase);
  });

  test('AuthProvider.named refuses a provider without an adapter', () {
    for (final name in ['', 'firebase', 'Supabase']) {
      expect(
        () => AuthProvider.named(name),
        throwsA(isA<UnknownAuthProvider>()),
        reason: name,
      );
    }
  });

  test('initAuth fails at start for an unknown provider', () {
    expect(
      () => initAuth(settingsFor('firebase')),
      throwsA(isA<UnknownAuthProvider>()),
    );
  });

  test('createAuthGateway fails for an unknown provider', () {
    expect(
      () => createAuthGateway(settingsFor('firebase')),
      throwsA(isA<UnknownAuthProvider>()),
    );
  });
}
