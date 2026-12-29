// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_sign_up.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthSignUp _$AuthSignUpFromJson(Map<String, dynamic> json) => AuthSignUp(
  email: json['email'] as String,
  password: json['password'] as String,
  deviceKey: json['device_key'] as String,
);

Map<String, dynamic> _$AuthSignUpToJson(AuthSignUp instance) =>
    <String, dynamic>{
      'email': instance.email,
      'password': instance.password,
      'device_key': instance.deviceKey,
    };
