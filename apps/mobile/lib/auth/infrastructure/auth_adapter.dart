import '../application/auth_gateway.dart';

/// An [AuthGateway] adapter that the composition root owns and disposes.
abstract interface class AuthAdapter implements AuthGateway {
  void dispose();
}
