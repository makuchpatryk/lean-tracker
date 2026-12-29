// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

import 'session.dart';

part 'sign_up_result.g.dart';

@JsonSerializable()
class SignUpResult {
  const SignUpResult({
    this.session,
  });
  
  factory SignUpResult.fromJson(Map<String, Object?> json) => _$SignUpResultFromJson(json);
  
  final Session? session;

  Map<String, Object?> toJson() => _$SignUpResultToJson(this);
}
