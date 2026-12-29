// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_exchange.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthExchange _$AuthExchangeFromJson(Map<String, dynamic> json) => AuthExchange(
  code: json['code'] as String,
  state: json['state'] as String,
  deviceKey: json['device_key'] as String,
);

Map<String, dynamic> _$AuthExchangeToJson(AuthExchange instance) =>
    <String, dynamic>{
      'code': instance.code,
      'state': instance.state,
      'device_key': instance.deviceKey,
    };
