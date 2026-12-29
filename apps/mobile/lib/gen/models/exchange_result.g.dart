// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'exchange_result.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ExchangeResult _$ExchangeResultFromJson(Map<String, dynamic> json) =>
    ExchangeResult(
      session: Session.fromJson(json['session'] as Map<String, dynamic>),
      flow: AuthFlow.fromJson(json['flow'] as String),
    );

Map<String, dynamic> _$ExchangeResultToJson(ExchangeResult instance) =>
    <String, dynamic>{
      'session': instance.session,
      'flow': _$AuthFlowEnumMap[instance.flow]!,
    };

const _$AuthFlowEnumMap = {
  AuthFlow.signin: 'signin',
  AuthFlow.signup: 'signup',
  AuthFlow.recovery: 'recovery',
  AuthFlow.reauth: 'reauth',
  AuthFlow.$unknown: r'$unknown',
};
