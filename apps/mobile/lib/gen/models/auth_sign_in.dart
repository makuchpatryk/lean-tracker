// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'auth_sign_in.g.dart';

@JsonSerializable()
class AuthSignIn {
  const AuthSignIn({
    required this.email,
    required this.password,
  });
  
  factory AuthSignIn.fromJson(Map<String, Object?> json) => _$AuthSignInFromJson(json);
  
  final String email;
  final String password;

  Map<String, Object?> toJson() => _$AuthSignInToJson(this);
}
