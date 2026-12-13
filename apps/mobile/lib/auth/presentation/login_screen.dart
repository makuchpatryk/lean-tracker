import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../ui/app_buttons.dart';
import '../../ui/app_text_field.dart';
import '../../ui/mascot.dart';
import '../../ui/social_icon_button.dart';
import '../../ui/theme.dart';
import '../../ui/tokens.dart';
import '../application/auth_gateway.dart';
import '../domain/auth_failure.dart';
import 'auth_controller.dart';
import 'auth_providers.dart';
import 'auth_failure_text.dart';

/// Board "Logowanie": sign in, forgot password, social sign-in and a link to the sign-up screen (UF-001).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    required this.onForgotPassword,
    required this.onSignUp,
    super.key,
  });

  final VoidCallback onForgotPassword;
  final VoidCallback onSignUp;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

/// What the user started, so only that button shows the spinner while the controller is busy.
enum _Pending { signIn, google, apple }

class _LoginScreenState extends ConsumerState<LoginScreen> {
  _Pending? _pending;
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final palette = context.palette;
    final state = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);
    final failure = state.failure;
    final failureText = failure == null ? null : authFailureText(l10n, failure);
    final emailError = failure is InvalidEmail ? failureText : null;
    final passwordError = failure is PasswordTooShort ? failureText : null;
    final generalError = emailError == null && passwordError == null
        ? failureText
        : null;
    final idle = !state.busy;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenPadding,
              vertical: 8,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Mascot(size: 72, semanticLabel: l10n.mascotLabel),
                  ),
                  if (ref.watch(signInNoticeProvider) case final notice?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        switch (notice) {
                          SignInNotice.accountDeleted =>
                            l10n.signInNoticeAccountDeleted,
                        },
                        textAlign: TextAlign.center,
                        style: nunito(
                          15,
                          AppWeights.semiBold,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  Text(
                    l10n.appTitle,
                    textAlign: TextAlign.center,
                    style: nunito(
                      30,
                      AppWeights.extraBold,
                      color: palette.primary,
                    ),
                  ),
                  Text(
                    l10n.loginTagline,
                    textAlign: TextAlign.center,
                    style: nunito(15, AppWeights.regular, color: palette.muted),
                  ),
                  const SizedBox(height: 12),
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
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    errorText: passwordError,
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: LinkButton(
                      label: l10n.forgotPasswordLink,
                      onPressed: idle ? widget.onForgotPassword : null,
                    ),
                  ),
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
                    label: l10n.signInButton,
                    loading: !idle && _pending == _Pending.signIn,
                    onPressed: idle
                        ? () {
                            _pending = _Pending.signIn;
                            controller.signIn(_email.text, _password.text);
                          }
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.orDivider,
                    textAlign: TextAlign.center,
                    style: nunito(13, AppWeights.regular, color: palette.muted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 16,
                    children: [
                      SocialIconButton(
                        icon: SocialIcon.google,
                        label: l10n.continueWithGoogle,
                        loading: !idle && _pending == _Pending.google,
                        onPressed: idle
                            ? () {
                                _pending = _Pending.google;
                                controller.signInWith(SocialProvider.google);
                              }
                            : null,
                      ),
                      SocialIconButton(
                        icon: SocialIcon.apple,
                        label: l10n.continueWithApple,
                        loading: !idle && _pending == _Pending.apple,
                        onPressed: idle
                            ? () {
                                _pending = _Pending.apple;
                                controller.signInWith(SocialProvider.apple);
                              }
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        l10n.noAccountPrompt,
                        style: nunito(
                          14,
                          AppWeights.regular,
                          color: palette.muted,
                        ),
                      ),
                      LinkButton(
                        label: l10n.signUpButton,
                        onPressed: idle ? widget.onSignUp : null,
                      ),
                    ],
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
