import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/app/config.dart';

void main() {
  test('missingConfigKeys names only the empty keys, in order', () {
    final missing = missingConfigKeys({
      'FIRST': 'value',
      'SECOND': '',
      'API_BASE_URL': '  ',
    });

    expect(missing, ['SECOND', 'API_BASE_URL']);
  });

  test('missingConfigKeys never returns a value (NFR-004)', () {
    final missing = missingConfigKeys({
      'API_BASE_URL': 'http://secret-host.example',
      'OTHER': '',
    });

    expect(missing.join(), isNot(contains('secret-host')));
  });

  test('the app needs only the address of the API (AD22)', () {
    expect(AppConfig.missingKeys, ['API_BASE_URL']);
  });

  test('auth callback URL is the registered deep link (PRD D-72)', () {
    expect(
      AppConfig.authCallbackUrl,
      'io.github.makuchpatryk.leantracker://auth-callback',
    );
  });
}
