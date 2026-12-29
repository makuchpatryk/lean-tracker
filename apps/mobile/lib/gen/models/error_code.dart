// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:json_annotation/json_annotation.dart';

@JsonEnum()
enum ErrorCode {
  @JsonValue('UNAUTHORIZED')
  unauthorized('UNAUTHORIZED'),
  @JsonValue('VALIDATION_ERROR')
  validationError('VALIDATION_ERROR'),
  @JsonValue('PRODUCT_NOT_FOUND')
  productNotFound('PRODUCT_NOT_FOUND'),
  @JsonValue('DUPLICATE_BARCODE')
  duplicateBarcode('DUPLICATE_BARCODE'),
  @JsonValue('FORBIDDEN')
  forbidden('FORBIDDEN'),
  @JsonValue('INTERNAL_ERROR')
  internalError('INTERNAL_ERROR'),
  @JsonValue('ACCOUNT_DELETED')
  accountDeleted('ACCOUNT_DELETED'),
  @JsonValue('ACCOUNT_DELETE_FAILED')
  accountDeleteFailed('ACCOUNT_DELETE_FAILED'),
  @JsonValue('QUOTA_EXCEEDED')
  quotaExceeded('QUOTA_EXCEEDED'),
  @JsonValue('RATE_LIMITED')
  rateLimited('RATE_LIMITED'),
  @JsonValue('REAUTH_REQUIRED')
  reauthRequired('REAUTH_REQUIRED'),
  @JsonValue('SERVICE_UNAVAILABLE')
  serviceUnavailable('SERVICE_UNAVAILABLE'),
  @JsonValue('WRONG_CREDENTIALS')
  wrongCredentials('WRONG_CREDENTIALS'),
  @JsonValue('EMAIL_NOT_CONFIRMED')
  emailNotConfirmed('EMAIL_NOT_CONFIRMED'),
  @JsonValue('EMAIL_ALREADY_REGISTERED')
  emailAlreadyRegistered('EMAIL_ALREADY_REGISTERED'),
  @JsonValue('AUTH_CODE_INVALID')
  authCodeInvalid('AUTH_CODE_INVALID'),
  @JsonValue('AUTH_UNAVAILABLE')
  authUnavailable('AUTH_UNAVAILABLE'),
  /// Default value for all unparsed values, allows backward compatibility when adding new values on the backend.
  $unknown(null);

  const ErrorCode(this.json);

  factory ErrorCode.fromJson(String json) => values.firstWhere(
        (e) => e.json == json,
        orElse: () => $unknown,
      );

  final String? json;

  @override
  String toString() => json?.toString() ?? super.toString();
  /// Returns all defined enum values excluding the $unknown value.
  static List<ErrorCode> get $valuesDefined => values.where((value) => value != $unknown).toList();
}
