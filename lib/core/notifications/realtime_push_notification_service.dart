import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:electiva_movil/core/config/app_config.dart';
import 'package:electiva_movil/core/notifications/firebase_push_config.dart';
import 'package:electiva_movil/core/notifications/system_notification_service.dart';
import 'package:electiva_movil/core/session/session_snapshot.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

@pragma('vm:entry-point')
Future<void> cariventFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  await RealtimePushNotificationService.ensureInitialized(
    fromBackgroundHandler: true,
  );
  await RealtimePushNotificationService.handleBackgroundMessage(message);
}

class RealtimePushNotificationService {
  RealtimePushNotificationService._();

  static const String _registerPath = '/notifications/register-device';
  static const String _unregisterPath = '/notifications/unregister-device';
  static const String _tokenCachePrefix = 'fcm_registered_token_v1_';

  static Future<void>? _initialization;
  static bool _isInitialized = false;
  static bool _listenersBound = false;
  static bool _backendRegistrationUnavailable = false;
  static bool _firebaseUnavailable = false;
  static SessionSnapshot? _activeSession;
  static StreamSubscription<String>? _tokenRefreshSubscription;

  static bool get isConfigured =>
      FirebasePushConfig.shouldAttemptInitialization && !_firebaseUnavailable;

  static Future<void> ensureInitialized({bool fromBackgroundHandler = false}) {
    if (!isConfigured) {
      return Future<void>.value();
    }
    if (_isInitialized) {
      return Future<void>.value();
    }
    final pending = _initialization;
    if (pending != null) {
      return pending;
    }
    _initialization = _initializeInternal(
      fromBackgroundHandler: fromBackgroundHandler,
    );
    return _initialization!;
  }

  static Future<void> _initializeInternal({
    required bool fromBackgroundHandler,
  }) async {
    if (!FirebasePushConfig.shouldAttemptInitialization) {
      _isInitialized = true;
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
    } catch (error) {
      _firebaseUnavailable = true;
      _isInitialized = true;
      debugPrint('Firebase push not available on this build: $error');
      return;
    }

    await SystemNotificationService.ensureInitialized(
      fromBackgroundWorker: true,
    );

    if (!_listenersBound) {
      FirebaseMessaging.onBackgroundMessage(
        cariventFirebaseMessagingBackgroundHandler,
      );
      FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      FirebaseMessaging.onMessageOpenedApp.listen(_handleOpenedMessage);
      _tokenRefreshSubscription = FirebaseMessaging.instance.onTokenRefresh
          .listen(_handleTokenRefresh);
      _listenersBound = true;
    }

    if (!fromBackgroundHandler) {
      final initialMessage = await FirebaseMessaging.instance
          .getInitialMessage();
      if (initialMessage != null) {
        _handleOpenedMessage(initialMessage);
      }
    }

    _isInitialized = true;
  }

  static Future<void> handleSessionChanged(
    SessionSnapshot? session, {
    bool refreshOnly = false,
  }) async {
    if (!isConfigured) {
      return;
    }

    await ensureInitialized();

    if (!_canUseSession(session)) {
      if (!refreshOnly) {
        await handleLogout(_activeSession ?? session);
      }
      return;
    }

    _activeSession = session;

    final permission = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final authorized =
        permission.authorizationStatus == AuthorizationStatus.authorized ||
        permission.authorizationStatus == AuthorizationStatus.provisional;
    if (!authorized) {
      debugPrint('FCM permission denied or unavailable.');
      return;
    }

    await FirebaseMessaging.instance.setAutoInitEnabled(true);
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null || token.trim().isEmpty) {
      debugPrint('FCM token not available yet.');
      return;
    }

    await _registerDeviceToken(session!, token.trim());
  }

  static Future<void> handleLogout(SessionSnapshot? session) async {
    if (!isConfigured) {
      return;
    }
    await ensureInitialized();

    final currentSession = session ?? _activeSession;
    _activeSession = null;

    final token = await FirebaseMessaging.instance.getToken();
    if (currentSession != null &&
        token != null &&
        token.trim().isNotEmpty &&
        !_backendRegistrationUnavailable) {
      await _unregisterDeviceToken(currentSession, token.trim());
    }

    await FirebaseMessaging.instance.setAutoInitEnabled(false);
    if (currentSession != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenCacheKey(currentSession));
    }
  }

  static Future<void> handleBackgroundMessage(RemoteMessage message) async {
    if (message.notification != null) {
      return;
    }
    await _showRemoteMessage(message);
  }

  static Future<void> dispose() async {
    await _tokenRefreshSubscription?.cancel();
    _tokenRefreshSubscription = null;
    _listenersBound = false;
    _activeSession = null;
    _firebaseUnavailable = false;
    _isInitialized = false;
    _initialization = null;
  }

  static bool _canUseSession(SessionSnapshot? session) {
    final token = session?.token.trim() ?? '';
    if (token.isEmpty) {
      return false;
    }
    return session?.hasPermission('READ_NOTIFICATIONS') == true;
  }

  static Future<void> _handleForegroundMessage(RemoteMessage message) async {
    await _showRemoteMessage(message);
  }

  static void _handleOpenedMessage(RemoteMessage message) {
    debugPrint('FCM notification opened: ${message.messageId}');
  }

  static Future<void> _handleTokenRefresh(String token) async {
    final session = _activeSession;
    if (!_canUseSession(session)) {
      return;
    }
    await _registerDeviceToken(session!, token.trim());
  }

  static Future<void> _showRemoteMessage(RemoteMessage message) async {
    final title =
        message.notification?.title?.trim() ??
        message.data['title']?.toString().trim() ??
        'Nueva notificacion';
    final body =
        message.notification?.body?.trim() ??
        message.data['body']?.toString().trim() ??
        message.data['message']?.toString().trim() ??
        'Tienes una nueva actividad en Carivent.';

    if (title.isEmpty || body.isEmpty) {
      return;
    }

    await SystemNotificationService.showPlainNotification(
      id: _notificationId(message),
      title: title,
      body: body,
      payload: jsonEncode({
        'messageId': message.messageId,
        'data': message.data,
      }),
    );
  }

  static int _notificationId(RemoteMessage message) {
    final explicit = int.tryParse(
      message.data['notificationId']?.toString().trim() ?? '',
    );
    if (explicit != null && explicit > 0) {
      return explicit;
    }
    return message.messageId?.hashCode ?? DateTime.now().millisecondsSinceEpoch;
  }

  static Future<void> _registerDeviceToken(
    SessionSnapshot session,
    String deviceToken,
  ) async {
    if (_backendRegistrationUnavailable) {
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final cacheKey = _tokenCacheKey(session);
    if (prefs.getString(cacheKey) == deviceToken) {
      return;
    }

    final dio = _authorizedDio(session.token);
    try {
      await dio.post<dynamic>(
        _registerPath,
        data: {'provider': 'FCM', 'platform': 'ANDROID', 'token': deviceToken},
      );
      await prefs.setString(cacheKey, deviceToken);
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 404 || status == 405) {
        _backendRegistrationUnavailable = true;
        debugPrint(
          'FCM backend registration endpoint unavailable. Front stays ready.',
        );
        return;
      }
      debugPrint('FCM token registration failed: ${error.message}');
    } catch (error) {
      debugPrint('FCM token registration failed: $error');
    } finally {
      dio.close(force: true);
    }
  }

  static Future<void> _unregisterDeviceToken(
    SessionSnapshot session,
    String deviceToken,
  ) async {
    final dio = _authorizedDio(session.token);
    try {
      await dio.post<dynamic>(_unregisterPath, data: {'token': deviceToken});
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 404 || status == 405) {
        _backendRegistrationUnavailable = true;
        return;
      }
      debugPrint('FCM token unregister failed: ${error.message}');
    } catch (error) {
      debugPrint('FCM token unregister failed: $error');
    } finally {
      dio.close(force: true);
    }
  }

  static Dio _authorizedDio(String sessionToken) {
    return Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
        headers: {'Authorization': 'Bearer $sessionToken'},
      ),
    );
  }

  static String _tokenCacheKey(SessionSnapshot session) {
    final userId = session.userId?.toString() ?? session.email ?? 'unknown';
    return '$_tokenCachePrefix$userId';
  }
}
