import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_adapter.dart';
import 'secure_session_storage.dart';
import 'supabase_auth_gateway.dart';

/// The identity service the app talks to, from the build-time config (`AUTH_PROVIDER`). The SDK of a
/// provider is used only in this folder; a new provider is a new adapter and a new case here (AD19).
enum AuthProvider {
  supabase;

  /// The provider named [name]; [UnknownAuthProvider] for a name the app has no adapter for.
  static AuthProvider named(String name) => switch (name) {
    'supabase' => AuthProvider.supabase,
    _ => throw UnknownAuthProvider(name),
  };
}

/// Thrown at start for an `AUTH_PROVIDER` value the app has no adapter for.
final class UnknownAuthProvider implements Exception {
  const UnknownAuthProvider(this.name);

  final String name;

  @override
  String toString() =>
      'UnknownAuthProvider: AUTH_PROVIDER "$name" is not supported '
      '(supported: supabase)';
}

/// What the auth adapters need from the build-time config. Built by `app/`, which owns the config.
final class AuthSettings {
  const AuthSettings({
    required this.provider,
    required this.url,
    required this.publicKey,
    required this.callbackUrl,
  });

  /// `AUTH_PROVIDER`.
  final String provider;

  /// `AUTH_URL`: the identity service's address (supabase: the project URL).
  final String url;

  /// `AUTH_PUBLIC_KEY`: the public client key (supabase: the anon key). Public by design.
  final String publicKey;

  /// The deep link the Auth emails and OAuth redirect to (PRD D-72).
  final String callbackUrl;
}

/// Starts the provider's SDK and restores the session from secure storage (PKCE flow, FR-001
/// criterion 3). Call once at start, before [createAuthGateway].
Future<void> initAuth(AuthSettings settings) async {
  switch (AuthProvider.named(settings.provider)) {
    case AuthProvider.supabase:
      await Supabase.initialize(
        url: settings.url,
        publishableKey: settings.publicKey,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: AuthFlowType.pkce,
          localStorage: SecureSessionStorage(),
        ),
      );
  }
}

/// The [AuthGateway] of the provider in [settings]. [initAuth] must have completed.
AuthAdapter createAuthGateway(AuthSettings settings) =>
    switch (AuthProvider.named(settings.provider)) {
      AuthProvider.supabase => SupabaseAuthGateway(
        Supabase.instance.client.auth,
        settings.callbackUrl,
      ),
    };
