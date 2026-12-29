// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

/// What the exchanged link was for. After recovery the app asks for a new password.
@JsonEnum()
enum AuthFlow {
  @JsonValue('signin')
  signin('signin'),
  @JsonValue('signup')
  signup('signup'),
  @JsonValue('recovery')
  recovery('recovery'),
  @JsonValue('reauth')
  reauth('reauth'),
  /// Default value for all unparsed values, allows backward compatibility when adding new values on the backend.
  $unknown(null);

  const AuthFlow(this.json);

  factory AuthFlow.fromJson(String json) => values.firstWhere(
        (e) => e.json == json,
        orElse: () => $unknown,
      );

  final String? json;

  @override
  String toString() => json?.toString() ?? super.toString();
  /// Returns all defined enum values excluding the $unknown value.
  static List<AuthFlow> get $valuesDefined => values.where((value) => value != $unknown).toList();
}
