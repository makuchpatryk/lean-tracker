// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'auth_flow.dart';
import 'session.dart';

part 'exchange_result.g.dart';

@JsonSerializable()
class ExchangeResult {
  const ExchangeResult({
    required this.session,
    required this.flow,
  });
  
  factory ExchangeResult.fromJson(Map<String, Object?> json) => _$ExchangeResultFromJson(json);
  
  final Session session;
  final AuthFlow flow;

  Map<String, Object?> toJson() => _$ExchangeResultToJson(this);
}
