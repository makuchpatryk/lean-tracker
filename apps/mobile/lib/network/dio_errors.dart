import 'package:dio/dio.dart';

/// Whether the call got no answer: no connection or a timeout, so it may work later. Chosen from the Dio
/// type, never from message text (AD5).
bool isOffline(DioException e) => switch (e.type) {
  DioExceptionType.connectionTimeout ||
  DioExceptionType.sendTimeout ||
  DioExceptionType.receiveTimeout ||
  DioExceptionType.connectionError => true,
  _ => false,
};
