import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/auth/infrastructure/auth_callback.dart';

void main() {
  const callbackUrl = 'app.test://auth-callback';

  AuthCallback? parse(String link) =>
      AuthCallback.tryParse(Uri.parse(link), callbackUrl: callbackUrl);

  test('a link with a code and a state is read', () {
    final callback = parse('$callbackUrl?state=s1&code=c1');

    expect(
      callback,
      isA<AuthCallbackCode>()
          .having((c) => c.code, 'code', 'c1')
          .having((c) => c.state, 'state', 's1'),
    );
  });

  test('an error or an incomplete link is a failure', () {
    for (final query in [
      '?error=access_denied&state=s1',
      '?code=c1',
      '?code=&state=s1',
      '',
    ]) {
      expect(
        parse('$callbackUrl$query'),
        isA<AuthCallbackFailed>(),
        reason: query,
      );
    }
  });

  test('another link is not a sign-in link', () {
    expect(parse('app.test://other?code=c1&state=s1'), isNull);
    expect(parse('https://auth-callback?code=c1&state=s1'), isNull);
  });
}
