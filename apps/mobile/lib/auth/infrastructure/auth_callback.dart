import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';

/// The links that open the app, the one that started it included.
Stream<Uri> authLinks() => AppLinks().uriLinkStream;

/// Opens the sign-in page of Google or Apple in the browser; it comes back through [authLinks].
Future<bool> openAuthPage(Uri page) =>
    launchUrl(page, mode: LaunchMode.externalApplication);

/// What a sign-in link brought back: from Google or Apple, or from a confirmation or reset email.
sealed class AuthCallback {
  const AuthCallback();

  /// Reads [link], or returns null when it is not the [callbackUrl] of the app. Links are untrusted: any app
  /// or page can send one.
  static AuthCallback? tryParse(Uri link, {required String callbackUrl}) {
    final expected = Uri.parse(callbackUrl);
    if (link.scheme != expected.scheme || link.host != expected.host) {
      return null;
    }
    final code = link.queryParameters['code'];
    final state = link.queryParameters['state'];
    if (code == null || code.isEmpty || state == null || state.isEmpty) {
      return const AuthCallbackFailed();
    }
    return AuthCallbackCode(code: code, state: state);
  }
}

/// A code to exchange for a session.
final class AuthCallbackCode extends AuthCallback {
  const AuthCallbackCode({required this.code, required this.state});

  final String code;
  final String state;
}

/// The provider reported an error (cancelled, expired link) or the link is not complete.
final class AuthCallbackFailed extends AuthCallback {
  const AuthCallbackFailed();
}
