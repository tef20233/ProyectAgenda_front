import 'package:flutter/foundation.dart';

class AppConfig {
  AppConfig._();

  static const String productionApiBaseUrl =
      'https://proyectagenda-production.up.railway.app/api/v1';
  static const String localHostApiBaseUrl = 'http://127.0.0.1:3000/api/v1';
  static const String localAndroidApiBaseUrl = 'http://192.168.18.5:3000/api/v1';

  static const String apiBaseUrlOverride = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static String get apiBaseUrl {
    final override = apiBaseUrlOverride.trim();
    if (override.isNotEmpty) {
      return override;
    }

    if (kDebugMode) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        return localAndroidApiBaseUrl;
      }
      return localHostApiBaseUrl;
    }

    return productionApiBaseUrl;
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 20);
}
