// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'auth_reset.g.dart';

@JsonSerializable()
class AuthReset {
  const AuthReset({
    required this.email,
    required this.deviceKey,
  });
  
  factory AuthReset.fromJson(Map<String, Object?> json) => _$AuthResetFromJson(json);
  
  final String email;
  @JsonKey(name: 'device_key')
  final String deviceKey;

  Map<String, Object?> toJson() => _$AuthResetToJson(this);
}
