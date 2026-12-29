/// Build-time configuration, read from `--dart-define-from-file=env/local.json` (git-ignored).
///
/// The app holds only the API base URL: it signs in through the API and has no key of the auth provider
/// (AD22, NFR-004, PRD §14).
abstract final class AppConfig {
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Deep link the auth provider redirects to after an email link or OAuth (PRD D-72). Registered in the
  /// Android manifest and in Info.plist, sent by the API and allowed in the Auth redirect URLs.
  static const authCallbackUrl =
      'io.github.makuchpatryk.leantracker://auth-callback';

  /// Names of the keys that are not set. Never contains values.
  static List<String> get missingKeys =>
      missingConfigKeys({'API_BASE_URL': apiBaseUrl});
}

/// Returns the names, in map order, whose value is empty. Only names leave this function, so a
/// message built from it cannot leak a value.
List<String> missingConfigKeys(Map<String, String> values) => [
  for (final entry in values.entries)
    if (entry.value.trim().isEmpty) entry.key,
];
