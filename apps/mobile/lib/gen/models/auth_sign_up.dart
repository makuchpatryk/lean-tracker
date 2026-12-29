// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'auth_sign_up.g.dart';

@JsonSerializable()
class AuthSignUp {
  const AuthSignUp({
    required this.email,
    required this.password,
    required this.deviceKey,
  });
  
  factory AuthSignUp.fromJson(Map<String, Object?> json) => _$AuthSignUpFromJson(json);
  
  final String email;

  /// The auth provider decides the shortest password.
  final String password;

  /// Random secret of this app installation. Only the device that started a flow can finish it.
  @JsonKey(name: 'device_key')
  final String deviceKey;

  Map<String, Object?> toJson() => _$AuthSignUpToJson(this);
}
