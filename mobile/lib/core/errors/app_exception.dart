import 'package:dio/dio.dart';

class AppException implements Exception {
  const AppException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  factory AppException.fromDio(DioException error) {
    final response = error.response;
    if (response != null) {
      final data = response.data;
      if (data is Map<String, dynamic> && data['message'] is String) {
        return AppException(
          data['message'] as String,
          statusCode: response.statusCode,
        );
      }
      return AppException(
        'Request failed (${response.statusCode ?? 'error'})',
        statusCode: response.statusCode,
      );
    }

    return switch (error.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        const AppException('Connection timed out. Please check your server.'),
      DioExceptionType.connectionError =>
        const AppException('Unable to reach Notee server. Check your connection.'),
      DioExceptionType.cancel => const AppException('Request was cancelled.'),
      _ => const AppException('An unexpected network error occurred.'),
    };
  }

  @override
  String toString() => message;
}
