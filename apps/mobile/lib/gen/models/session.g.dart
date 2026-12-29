// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'session.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Session _$SessionFromJson(Map<String, dynamic> json) => Session(
  accessToken: json['access_token'] as String,
  refreshToken: json['refresh_token'] as String,
  expiresAt: DateTime.parse(json['expires_at'] as String),
  userId: json['user_id'] as String,
  reauthMethod: ReauthMethod.fromJson(json['reauth_method'] as String),
  email: json['email'] as String?,
);

Map<String, dynamic> _$SessionToJson(Session instance) => <String, dynamic>{
  'access_token': instance.accessToken,
  'refresh_token': instance.refreshToken,
  'expires_at': instance.expiresAt.toIso8601String(),
  'user_id': instance.userId,
  'email': instance.email,
  'reauth_method': _$ReauthMethodEnumMap[instance.reauthMethod]!,
};

const _$ReauthMethodEnumMap = {
  ReauthMethod.password: 'password',
  ReauthMethod.google: 'google',
  ReauthMethod.apple: 'apple',
  ReauthMethod.$unknown: r'$unknown',
};
