import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../gen/models/session.dart';

/// Keeps the session and the device key in the platform keystore (Android Keystore, iOS Keychain; PRD
/// §14, D-74). Neither is ever logged.
class AuthSessionStore {
  const AuthSessionStore([this._storage = const FlutterSecureStorage()]);

  static const _sessionKey = 'lean_tracker_session';
  static const _deviceKey = 'lean_tracker_device_key';

  /// The session of the Supabase SDK, which the app used before task 17. It is not read, only removed.
  static const _oldSessionKey = 'lean_tracker_supabase_session';

  final FlutterSecureStorage _storage;

  /// The stored session, or null when there is none or it cannot be read.
  Future<Session?> read() async {
    try {
      await _storage.delete(key: _oldSessionKey);
      final stored = await _storage.read(key: _sessionKey);
      if (stored == null) return null;
      return Session.fromJson(jsonDecode(stored) as Map<String, Object?>);
    } on Exception {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<void> write(Session session) =>
      _storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));

  Future<void> clear() => _storage.delete(key: _sessionKey);

  /// The random secret of this installation, made on first use. The API accepts a sign-in link only
  /// together with the key of the phone that asked for it, so an app that catches the link gets nothing.
  Future<String> deviceKey() async {
    final stored = await _storage.read(key: _deviceKey);
    if (stored != null) return stored;
    final random = Random.secure();
    final created = base64UrlEncode(
      List<int>.generate(32, (_) => random.nextInt(256)),
    );
    await _storage.write(key: _deviceKey, value: created);
    return created;
  }
}
