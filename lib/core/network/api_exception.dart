import 'package:dio/dio.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.details});

  final String message;
  final int? statusCode;
  final dynamic details;

  factory ApiException.fromDio(DioException error) {
    final statusCode = error.response?.statusCode;
    final responseData = error.response?.data;

    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.type == DioExceptionType.receiveTimeout) {
      return ApiException('Tiempo de espera agotado al conectar con el backend.');
    }

    if (error.type == DioExceptionType.connectionError) {
      return ApiException(
        'No fue posible conectar con el backend. Verifica la URL y la red.',
      );
    }

    if (statusCode != null) {
      final message = _extractMessage(responseData, fallback: 'Error HTTP $statusCode');
      return ApiException(
        message,
        statusCode: statusCode,
        details: responseData,
      );
    }

    return ApiException(
      error.message ?? 'Ocurrio un error de red inesperado.',
      details: responseData,
    );
  }

  @override
  String toString() {
    if (statusCode != null) {
      return '$message (status: $statusCode)';
    }
    return message;
  }

  static bool hasStatus(Object? error, int status) {
    if (error is ApiException) {
      return error.statusCode == status;
    }

    final message = error?.toString().toLowerCase() ?? '';
    if (message.isEmpty) {
      return false;
    }

    return message.contains('status: $status') ||
        message.contains('http $status') ||
        message.contains('error $status') ||
        (status == 404 && message.contains('not found'));
  }

  static bool isNotFound(Object? error) => hasStatus(error, 404);

  static String _extractMessage(
    dynamic responseData, {
    required String fallback,
  }) {
    if (responseData is Map) {
      final rawMessage = responseData['message'];
      final baseMessage = (rawMessage is String && rawMessage.trim().isNotEmpty)
          ? rawMessage.trim()
          : fallback;

      final data = responseData['data'];
      if (data is List && data.isNotEmpty) {
        final details = data
            .whereType<Map>()
            .map((entry) {
              final field = entry['field']?.toString();
              final message = entry['message']?.toString();
              if (field != null &&
                  field.trim().isNotEmpty &&
                  message != null &&
                  message.trim().isNotEmpty) {
                return '$field: $message';
              }
              if (message != null && message.trim().isNotEmpty) {
                return message.trim();
              }
              return null;
            })
            .whereType<String>()
            .toList();

        if (details.isNotEmpty) {
          return '$baseMessage. ${details.join(' | ')}';
        }
      }

      return baseMessage;
    }
    return fallback;
  }
}
