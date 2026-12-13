@Tags(['widget'])
library;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lean_tracker/auth/auth.dart';

import '../../support/a11y_harness.dart';
import '../../support/fakes.dart';

Future<void> _pump(WidgetTester tester, A11yVariant v, Widget screen) async {
  useTallPhone(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [authGatewayProvider.overrideWithValue(FakeAuthGateway())],
      child: a11yApp(v, screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  a11yScreenTests(
    'Login',
    (tester, v) =>
        _pump(tester, v, LoginScreen(onForgotPassword: () {}, onSignUp: () {})),
  );
  a11yScreenTests(
    'Sign up',
    (tester, v) => _pump(tester, v, SignUpScreen(onBack: () {})),
  );
  a11yScreenTests(
    'Forgot password',
    (tester, v) => _pump(tester, v, ForgotPasswordScreen(onBack: () {})),
  );
  a11yScreenTests(
    'Check email',
    (tester, v) => _pump(tester, v, const CheckEmailScreen()),
  );
  a11yScreenTests(
    'New password',
    (tester, v) => _pump(tester, v, const NewPasswordScreen()),
  );
}
