// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'auth_started.g.dart';

@JsonSerializable()
class AuthStarted {
  const AuthStarted({
    required this.url,
  });
  
  factory AuthStarted.fromJson(Map<String, Object?> json) => _$AuthStartedFromJson(json);
  
  final String url;

  Map<String, Object?> toJson() => _$AuthStartedToJson(this);
}
