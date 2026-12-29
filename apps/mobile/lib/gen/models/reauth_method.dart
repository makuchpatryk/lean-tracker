// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

/// How the user proves who they are again before the account is deleted (FR-016).
@JsonEnum()
enum ReauthMethod {
  @JsonValue('password')
  password('password'),
  @JsonValue('google')
  google('google'),
  @JsonValue('apple')
  apple('apple'),
  /// Default value for all unparsed values, allows backward compatibility when adding new values on the backend.
  $unknown(null);

  const ReauthMethod(this.json);

  factory ReauthMethod.fromJson(String json) => values.firstWhere(
        (e) => e.json == json,
        orElse: () => $unknown,
      );

  final String? json;

  @override
  String toString() => json?.toString() ?? super.toString();
  /// Returns all defined enum values excluding the $unknown value.
  static List<ReauthMethod> get $valuesDefined => values.where((value) => value != $unknown).toList();
}
