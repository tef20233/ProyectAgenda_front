import 'package:dio/dio.dart';
import 'package:electiva_movil/core/config/app_config.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:flutter/foundation.dart';

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();
  String? _authToken;
  Future<void> Function()? onUnauthorized;

  late final Dio _dio =
      Dio(
          BaseOptions(
            baseUrl: AppConfig.apiBaseUrl,
            connectTimeout: AppConfig.connectTimeout,
            receiveTimeout: AppConfig.receiveTimeout,
            contentType: Headers.jsonContentType,
            responseType: ResponseType.json,
          ),
        )
        ..interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              final path = options.path.toLowerCase();
              const publicAuthSuffixes = <String>[
                '/auth/login',
                '/auth/register',
                '/auth/request-email-verification',
                '/auth/resend-email-verification',
                '/auth/verify-email',
                '/auth/request-password-reset',
                '/auth/reset-password',
              ];
              final isPublicAuthEndpoint = publicAuthSuffixes.any(
                path.endsWith,
              );

              if (isPublicAuthEndpoint) {
                options.headers.remove('Authorization');
                handler.next(options);
                return;
              }

              if (_authToken != null &&
                  _authToken!.isNotEmpty &&
                  !options.headers.containsKey('Authorization')) {
                options.headers['Authorization'] = 'Bearer $_authToken';
              }
              handler.next(options);
            },
            onError: (error, handler) {
              final statusCode = error.response?.statusCode;
              if (statusCode == 401 &&
                  _authToken != null &&
                  _authToken!.isNotEmpty &&
                  onUnauthorized != null) {
                onUnauthorized!.call();
              }
              handler.next(error);
            },
          ),
        )
        ..interceptors.add(
          LogInterceptor(
            requestBody: true,
            responseBody: true,
            logPrint: (line) => debugPrint(line.toString()),
          ),
        );

  String get baseUrl => _dio.options.baseUrl;

  void setAuthToken(String? token) {
    _authToken = token;
  }

  Future<Response<dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) async {
    try {
      return await _dio.get<dynamic>(
        path,
        queryParameters: queryParameters,
        options: Options(headers: headers),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Response<dynamic>> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) async {
    try {
      return await _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: Options(headers: headers),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Response<dynamic>> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) async {
    try {
      return await _dio.put<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: Options(headers: headers),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }

  Future<Response<dynamic>> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Map<String, String>? headers,
  }) async {
    try {
      return await _dio.delete<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: Options(headers: headers),
      );
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
