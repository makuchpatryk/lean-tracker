// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

part 'auth_refresh.g.dart';

@JsonSerializable()
class AuthRefresh {
  const AuthRefresh({
    required this.refreshToken,
  });
  
  factory AuthRefresh.fromJson(Map<String, Object?> json) => _$AuthRefreshFromJson(json);
  
  @JsonKey(name: 'refresh_token')
  final String refreshToken;

  Map<String, Object?> toJson() => _$AuthRefreshToJson(this);
}
