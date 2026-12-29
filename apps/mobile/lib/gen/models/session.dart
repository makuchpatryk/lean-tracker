// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'reauth_method.dart';

part 'session.g.dart';

/// The tokens of a signed-in user. Never logged and never stored by the API.
@JsonSerializable()
class Session {
  const Session({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
    required this.userId,
    required this.reauthMethod,
    this.email,
  });
  
  factory Session.fromJson(Map<String, Object?> json) => _$SessionFromJson(json);
  
  @JsonKey(name: 'access_token')
  final String accessToken;
  @JsonKey(name: 'refresh_token')
  final String refreshToken;

  /// When the access token expires.
  @JsonKey(name: 'expires_at')
  final DateTime expiresAt;
  @JsonKey(name: 'user_id')
  final String userId;
  final String? email;
  @JsonKey(name: 'reauth_method')
  final ReauthMethod reauthMethod;

  Map<String, Object?> toJson() => _$SessionToJson(this);
}
