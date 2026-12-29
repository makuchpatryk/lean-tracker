// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'auth_exchange.g.dart';

@JsonSerializable()
class AuthExchange {
  const AuthExchange({
    required this.code,
    required this.state,
    required this.deviceKey,
  });
  
  factory AuthExchange.fromJson(Map<String, Object?> json) => _$AuthExchangeFromJson(json);
  
  final String code;
  final String state;
  @JsonKey(name: 'device_key')
  final String deviceKey;

  Map<String, Object?> toJson() => _$AuthExchangeToJson(this);
}
