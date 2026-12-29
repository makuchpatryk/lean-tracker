// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'oauth_provider.dart';
import 'oauth_purpose.dart';

part 'auth_oauth_start.g.dart';

@JsonSerializable()
class AuthOauthStart {
  const AuthOauthStart({
    required this.provider,
    required this.purpose,
    required this.deviceKey,
  });
  
  factory AuthOauthStart.fromJson(Map<String, Object?> json) => _$AuthOauthStartFromJson(json);
  
  final OauthProvider provider;
  final OauthPurpose purpose;
  @JsonKey(name: 'device_key')
  final String deviceKey;

  Map<String, Object?> toJson() => _$AuthOauthStartToJson(this);
}
