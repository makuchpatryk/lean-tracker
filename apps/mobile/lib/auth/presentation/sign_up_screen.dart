import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/app_text_field.dart';
import '../../ui/mascot.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../domain/auth_failure.dart';
import 'auth_controller.dart';
import 'auth_failure_text.dart';

/// Sign-up screen: email, password and the password again (FR-001). A success needs no navigation here:
/// the route guard moves to the check-email screen.
class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({required this.onBack, super.key});

  final VoidCallback onBack;

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _repeat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final state = ref.watch(authControllerProvider);
    final failure = state.failure;
    final failureText = failure == null ? null : authFailureText(l10n, failure);
    final emailError =
        failure is InvalidEmail || failure is EmailAlreadyRegistered
        ? failureText
        : null;
    final passwordError = failure is PasswordTooShort ? failureText : null;
    final repeatError = failure is PasswordsDoNotMatch ? failureText : null;
    final generalError =
        emailError == null && passwordError == null && repeatError == null
        ? failureText
        : null;
    final idle = !state.busy;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenPadding,
              vertical: AppSpacing.gap,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Mascot(size: 88, semanticLabel: l10n.mascotLabel),
                  ),
                  Semantics(
                    header: true,
                    child: Text(
                      l10n.signUpTitle,
                      textAlign: TextAlign.center,
                      style: nunito(28, AppWeights.bold, color: palette.ink),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    label: l10n.emailLabel,
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    errorText: emailError,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: l10n.passwordLabel,
                    controller: _password,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.next,
                    errorText: passwordError,
                  ),
                  const SizedBox(height: 12),
                  AppTextField(
                    label: l10n.repeatPasswordLabel,
                    controller: _repeat,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    textInputAction: TextInputAction.done,
                    errorText: repeatError,
                  ),
                  const SizedBox(height: 16),
                  if (generalError != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          generalError,
                          textAlign: TextAlign.center,
                          style: nunito(
                            14,
                            AppWeights.regular,
                            color: palette.error,
                          ),
                        ),
                      ),
                    ),
                  PrimaryButton(
                    label: l10n.createAccountButton,
                    loading: !idle,
                    onPressed: idle
                        ? () => ref
                              .read(authControllerProvider.notifier)
                              .signUp(_email.text, _password.text, _repeat.text)
                        : null,
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: l10n.backToSignIn,
                    onPressed: idle ? widget.onBack : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
