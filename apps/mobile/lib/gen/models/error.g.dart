// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'error.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Error _$ErrorFromJson(Map<String, dynamic> json) => Error(
  code: ErrorCode.fromJson(json['code'] as String),
  message: json['message'] as String,
);

Map<String, dynamic> _$ErrorToJson(Error instance) => <String, dynamic>{
  'code': _$ErrorCodeEnumMap[instance.code]!,
  'message': instance.message,
};

const _$ErrorCodeEnumMap = {
  ErrorCode.unauthorized: 'UNAUTHORIZED',
  ErrorCode.validationError: 'VALIDATION_ERROR',
  ErrorCode.productNotFound: 'PRODUCT_NOT_FOUND',
  ErrorCode.duplicateBarcode: 'DUPLICATE_BARCODE',
  ErrorCode.forbidden: 'FORBIDDEN',
  ErrorCode.internalError: 'INTERNAL_ERROR',
  ErrorCode.accountDeleted: 'ACCOUNT_DELETED',
  ErrorCode.accountDeleteFailed: 'ACCOUNT_DELETE_FAILED',
  ErrorCode.$unknown: r'$unknown',
};
