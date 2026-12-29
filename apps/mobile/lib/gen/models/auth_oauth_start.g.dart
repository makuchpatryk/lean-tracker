// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'auth_oauth_start.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AuthOauthStart _$AuthOauthStartFromJson(Map<String, dynamic> json) =>
    AuthOauthStart(
      provider: OauthProvider.fromJson(json['provider'] as String),
      purpose: OauthPurpose.fromJson(json['purpose'] as String),
      deviceKey: json['device_key'] as String,
    );

Map<String, dynamic> _$AuthOauthStartToJson(AuthOauthStart instance) =>
    <String, dynamic>{
      'provider': _$OauthProviderEnumMap[instance.provider]!,
      'purpose': _$OauthPurposeEnumMap[instance.purpose]!,
      'device_key': instance.deviceKey,
    };

const _$OauthProviderEnumMap = {
  OauthProvider.google: 'google',
  OauthProvider.apple: 'apple',
  OauthProvider.$unknown: r'$unknown',
};

const _$OauthPurposeEnumMap = {
  OauthPurpose.signin: 'signin',
  OauthPurpose.reauth: 'reauth',
  OauthPurpose.$unknown: r'$unknown',
};
