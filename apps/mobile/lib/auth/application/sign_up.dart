import '../domain/auth_failure.dart';
import '../domain/email.dart';
import '../domain/password.dart';
import 'auth_gateway.dart';

/// Creates an account with email and a repeated password (FR-001). Invalid input never reaches the gateway.
class SignUp {
  const SignUp(this._gateway);

  final AuthGateway _gateway;

  Future<AuthResult> call(
    String rawEmail,
    String rawPassword,
    String rawRepeat,
  ) async {
    final email = Email.tryParse(rawEmail);
    if (email == null) return const AuthError(InvalidEmail());
    final password = Password.tryParse(rawPassword);
    if (password == null) return const AuthError(PasswordTooShort());
    if (rawPassword != rawRepeat) return const AuthError(PasswordsDoNotMatch());
    return _gateway.signUp(email, password);
  }
}
