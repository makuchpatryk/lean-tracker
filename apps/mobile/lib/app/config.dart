import '../auth/auth.dart';

/// Build-time configuration, read from `--dart-define-from-file=env/local.json` (git-ignored).
///
/// The app holds only the auth provider's name, its URL and public key, and the API base URL. All are
/// public by design: no admin or service-role key exists in the app (NFR-004, PRD §14).
abstract final class AppConfig {
  /// Which identity service the auth adapters talk to (today `supabase`; AD19).
  static const authProvider = String.fromEnvironment('AUTH_PROVIDER');
  static const authUrl = String.fromEnvironment('AUTH_URL');
  static const authPublicKey = String.fromEnvironment('AUTH_PUBLIC_KEY');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Deep link the identity service redirects to after an email link or OAuth (PRD D-72). Registered in
  /// the Android manifest and in Info.plist, and allowed in the Auth redirect URLs.
  static const authCallbackUrl =
      'io.github.makuchpatryk.leantracker://auth-callback';

  /// Names of the keys that are not set. Never contains values.
  static List<String> get missingKeys => missingConfigKeys({
    'AUTH_PROVIDER': authProvider,
    'AUTH_URL': authUrl,
    'AUTH_PUBLIC_KEY': authPublicKey,
    'API_BASE_URL': apiBaseUrl,
  });

  /// What the auth adapters need (`auth` does not import `app/`).
  static const authSettings = AuthSettings(
    provider: authProvider,
    url: authUrl,
    publicKey: authPublicKey,
    callbackUrl: authCallbackUrl,
  );
}

/// Returns the names, in map order, whose value is empty. Only names leave this function, so a
/// message built from it cannot leak a value.
List<String> missingConfigKeys(Map<String, String> values) => [
  for (final entry in values.entries)
    if (entry.value.trim().isEmpty) entry.key,
];
