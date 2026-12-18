import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/config.dart';

void main() {
  test('missingConfigKeys names only the empty keys, in order', () {
    final missing = missingConfigKeys({
      'AUTH_PROVIDER': 'supabase',
      'AUTH_URL': 'http://10.0.2.2:54321',
      'AUTH_PUBLIC_KEY': '',
      'API_BASE_URL': '  ',
    });

    expect(missing, ['AUTH_PUBLIC_KEY', 'API_BASE_URL']);
  });

  test('missingConfigKeys never returns a value (NFR-004)', () {
    final missing = missingConfigKeys({
      'AUTH_URL': 'http://secret-host.example',
      'AUTH_PUBLIC_KEY': '',
    });

    expect(missing.join(), isNot(contains('secret-host')));
  });

  test('AppConfig.missingKeys lists all four keys without dart-defines', () {
    expect(AppConfig.missingKeys, [
      'AUTH_PROVIDER',
      'AUTH_URL',
      'AUTH_PUBLIC_KEY',
      'API_BASE_URL',
    ]);
  });

  test('auth settings carry the config to the auth adapters', () {
    const settings = AppConfig.authSettings;

    expect(settings.provider, AppConfig.authProvider);
    expect(settings.url, AppConfig.authUrl);
    expect(settings.publicKey, AppConfig.authPublicKey);
    expect(settings.callbackUrl, AppConfig.authCallbackUrl);
  });

  test('auth callback URL is the registered deep link (PRD D-72)', () {
    expect(
      AppConfig.authCallbackUrl,
      'io.github.makuchpatryk.leantracker://auth-callback',
    );
  });
}
