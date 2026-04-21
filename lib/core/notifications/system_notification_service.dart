import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:electiva_movil/core/config/app_config.dart';
import 'package:electiva_movil/core/session/session_snapshot.dart';
import 'package:electiva_movil/core/session/session_storage.dart';
import 'package:electiva_movil/core/utils/json_extractors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

@pragma('vm:entry-point')
void cariventNotificationTapBackground(NotificationResponse response) {
  // Tapping a notification should wake the app; routing can be layered later.
}

@pragma('vm:entry-point')
void cariventNotificationCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await SystemNotificationService.ensureInitialized(
        fromBackgroundWorker: true,
      );
      switch (task) {
        case SystemNotificationService.backgroundSyncTaskName:
          await SystemNotificationService.syncNow(seedExisting: false);
          return true;
        case SystemNotificationService.reminderSyncTaskName:
          await SystemNotificationService.syncEventRemindersNow();
          return true;
        default:
          return true;
      }
    } catch (error, stackTrace) {
      debugPrint('Notification background sync failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      return false;
    }
  });
}

class SystemNotificationService {
  SystemNotificationService._();

  static const String backgroundWorkerUniqueName =
      'carivent-notification-sync-worker';
  static const String warmupWorkerUniqueName =
      'carivent-notification-sync-warmup';
  static const String reminderWorkerUniqueName =
      'carivent-event-reminder-sync-worker';
  static const String reminderWarmupWorkerUniqueName =
      'carivent-event-reminder-sync-warmup';
  static const String backgroundSyncTaskName = 'cariventNotificationSyncTask';
  static const String reminderSyncTaskName = 'cariventEventReminderSyncTask';
  static const String notificationChannelId = 'carivent_activity';
  static const String notificationChannelName = 'Carivent Activity';
  static const String notificationChannelDescription =
      'Avisos de compras, tickets, recordatorios y novedades de eventos.';
  static const String _cursorKeyPrefix = 'notification_last_seen_v1_';
  static const String _eventReminderKeyPrefix = 'event_reminder_v1_';
  static const String _summaryNotificationTag = 'carivent-activity-summary';

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
        notificationChannelId,
        notificationChannelName,
        description: notificationChannelDescription,
        importance: Importance.high,
      );

  static Future<void>? _initialization;
  static Future<void>? _workmanagerInitialization;
  static bool _isInitialized = false;
  static bool _isWorkmanagerInitialized = false;

  static bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> ensureInitialized({bool fromBackgroundWorker = false}) async {
    if (!_isInitialized) {
      final pending = _initialization;
      if (pending != null) {
        await pending;
      } else {
        _initialization = _initializeInternal(
          fromBackgroundWorker: fromBackgroundWorker,
        );
        await _initialization!;
      }
    }

    if (!fromBackgroundWorker) {
      await _ensureWorkmanagerInitialized();
    }
  }

  static Future<void> _initializeInternal({
    required bool fromBackgroundWorker,
  }) async {
    if (!_isSupported) {
      _isInitialized = true;
      return;
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _localNotifications.initialize(
      settings: settings,
      onDidReceiveBackgroundNotificationResponse:
          cariventNotificationTapBackground,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);

    _isInitialized = true;
  }

  static Future<void> _ensureWorkmanagerInitialized() async {
    if (!_isSupported || _isWorkmanagerInitialized) {
      return;
    }

    final pending = _workmanagerInitialization;
    if (pending != null) {
      await pending;
      return;
    }

    _workmanagerInitialization = Workmanager()
        .initialize(cariventNotificationCallbackDispatcher)
        .then((_) {
          _isWorkmanagerInitialized = true;
        });
    try {
      await _workmanagerInitialization!;
    } catch (_) {
      _workmanagerInitialization = null;
      rethrow;
    }
  }

  static Future<void> handleSessionChanged(
    SessionSnapshot? session, {
    bool seedExisting = true,
  }) async {
    await ensureInitialized();
    if (!_isSupported) {
      return;
    }

    if (!_canSyncForSession(session)) {
      await stopBackgroundSync();
      return;
    }

    await requestPermissionIfNeeded();
    await _scheduleBackgroundSync();
    await scheduleWarmupSync();
    await _syncForSession(session!, seedExisting: seedExisting);
  }

  static Future<void> requestPermissionIfNeeded() async {
    if (!_isSupported) {
      return;
    }
    await ensureInitialized();
    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  static Future<void> stopBackgroundSync() async {
    if (!_isSupported) {
      return;
    }
    await ensureInitialized();
    await Workmanager().cancelByUniqueName(backgroundWorkerUniqueName);
    await Workmanager().cancelByUniqueName(warmupWorkerUniqueName);
    await stopReminderBackgroundSync();
  }

  static Future<void> scheduleWarmupSync() async {
    if (!_isSupported) {
      return;
    }
    await ensureInitialized();
    await Workmanager().registerOneOffTask(
      warmupWorkerUniqueName,
      backgroundSyncTaskName,
      initialDelay: const Duration(minutes: 2),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  static Future<void> handleReminderSessionChanged(
    SessionSnapshot? session,
  ) async {
    await ensureInitialized();
    if (!_isSupported) {
      return;
    }

    if (!_canSyncEventReminders(session)) {
      await stopReminderBackgroundSync();
      return;
    }

    await requestPermissionIfNeeded();
    await _scheduleReminderSync();
    await _syncEventRemindersForSession(session!);
  }

  static Future<void> stopReminderBackgroundSync() async {
    if (!_isSupported) {
      return;
    }
    await ensureInitialized();
    await Workmanager().cancelByUniqueName(reminderWorkerUniqueName);
    await Workmanager().cancelByUniqueName(reminderWarmupWorkerUniqueName);
  }

  static Future<void> scheduleReminderWarmupSync() async {
    if (!_isSupported) {
      return;
    }
    await ensureInitialized();
    await Workmanager().registerOneOffTask(
      reminderWarmupWorkerUniqueName,
      reminderSyncTaskName,
      initialDelay: const Duration(minutes: 2),
      existingWorkPolicy: ExistingWorkPolicy.replace,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  static Future<int> syncNow({bool seedExisting = false}) async {
    await ensureInitialized();
    if (!_isSupported) {
      return 0;
    }

    final session = await SessionStorage().readSession();
    if (!_canSyncForSession(session)) {
      return 0;
    }

    return _syncForSession(session!, seedExisting: seedExisting);
  }

  static Future<int> syncEventRemindersNow() async {
    await ensureInitialized();
    if (!_isSupported) {
      return 0;
    }

    final session = await SessionStorage().readSession();
    if (!_canSyncEventReminders(session)) {
      return 0;
    }

    return _syncEventRemindersForSession(session!);
  }

  static bool _canSyncForSession(SessionSnapshot? session) {
    final token = session?.token.trim() ?? '';
    if (token.isEmpty) {
      return false;
    }
    return session?.hasPermission('READ_NOTIFICATIONS') == true ||
        session?.hasPermission('READ_TICKETS') == true;
  }

  static bool _canSyncEventReminders(SessionSnapshot? session) {
    final token = session?.token.trim() ?? '';
    if (token.isEmpty) {
      return false;
    }
    return session?.hasPermission('READ_TICKETS') == true;
  }

  static Future<void> _scheduleBackgroundSync() async {
    await _ensureWorkmanagerInitialized();
    await Workmanager().registerPeriodicTask(
      backgroundWorkerUniqueName,
      backgroundSyncTaskName,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  static Future<void> _scheduleReminderSync() async {
    await _ensureWorkmanagerInitialized();
    await Workmanager().registerPeriodicTask(
      reminderWorkerUniqueName,
      reminderSyncTaskName,
      frequency: const Duration(minutes: 15),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.connected),
    );
  }

  static Future<int> _syncForSession(
    SessionSnapshot session, {
    required bool seedExisting,
  }) async {
    var freshCount = 0;
    if (session.hasPermission('READ_NOTIFICATIONS')) {
      final notifications = await _fetchUnreadNotifications(session.token);
      if (notifications.isNotEmpty) {
        final cursorKey = _cursorKeyForSession(session);
        final prefs = await SharedPreferences.getInstance();
        final lastSeenId = prefs.getInt(cursorKey);
        final maxId = notifications
            .map((item) => _notificationId(item))
            .fold<int>(0, (value, item) => item > value ? item : value);

        if (maxId > 0) {
          if (lastSeenId == null && seedExisting) {
            await prefs.setInt(cursorKey, maxId);
          } else {
            final threshold = lastSeenId ?? 0;
            final fresh =
                notifications
                    .where((item) => _notificationId(item) > threshold)
                    .toList()
                  ..sort((a, b) => _notificationId(a).compareTo(_notificationId(b)));

            if (fresh.isNotEmpty) {
              await prefs.setInt(cursorKey, maxId);

              for (final notification in fresh) {
                await _showSystemNotification(notification);
              }

              if (fresh.length > 1) {
                await _showSummaryNotification(fresh.length);
              }

              freshCount = fresh.length;
            } else if (lastSeenId == null) {
              await prefs.setInt(cursorKey, maxId);
            }
          }
        }
      }
    }

    final reminderCount = session.hasPermission('READ_TICKETS')
        ? await _syncEventRemindersForSession(session)
        : 0;
    return freshCount + reminderCount;
  }

  static String _cursorKeyForSession(SessionSnapshot session) {
    final scope =
        session.userId?.toString() ?? session.token.hashCode.toString();
    return '$_cursorKeyPrefix$scope';
  }

  static Future<List<Map<String, dynamic>>> _fetchUnreadNotifications(
    String token,
  ) async {
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {'Authorization': 'Bearer $token'},
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
      ),
    );

    try {
      final response = await dio.get<dynamic>(
        '/notifications/get-notifications',
        queryParameters: {'all': true, 'onlyUnread': true, 'limit': 50},
      );
      final root = findFirstMap(response.data);
      final data = root['data'];
      final list = data is Map ? findFirstList(data) : findFirstList(root);
      return list
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 401 || statusCode == 403 || statusCode == 404) {
        return const [];
      }
      debugPrint('Notification sync request failed: ${error.message}');
      return const [];
    } catch (error) {
      debugPrint('Notification sync parse failed: $error');
      return const [];
    } finally {
      dio.close(force: true);
    }
  }

  static Future<List<Map<String, dynamic>>> _fetchTickets(String token) async {
    final dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: {'Authorization': 'Bearer $token'},
        contentType: Headers.jsonContentType,
        responseType: ResponseType.json,
      ),
    );

    try {
      final response = await dio.get<dynamic>(
        '/tickets/get-tickets',
        queryParameters: {'all': true, 'limit': 50},
      );
      final root = findFirstMap(response.data);
      final data = root['data'];
      final list = data is Map ? findFirstList(data) : findFirstList(root);
      return list
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (error) {
      final statusCode = error.response?.statusCode;
      if (statusCode == 401 || statusCode == 403 || statusCode == 404) {
        return const [];
      }
      debugPrint('Ticket reminder sync request failed: ${error.message}');
      return const [];
    } catch (error) {
      debugPrint('Ticket reminder sync parse failed: $error');
      return const [];
    } finally {
      dio.close(force: true);
    }
  }

  static Future<int> _syncEventRemindersForSession(SessionSnapshot session) async {
    final tickets = await _fetchTickets(session.token);
    if (tickets.isEmpty) {
      return 0;
    }

    final now = DateTime.now();
    var count = 0;
    for (final ticket in tickets) {
      final stage = _ticketReminderStage(ticket, now);
      if (stage == null) {
        continue;
      }

      final ticketId = _ticketId(ticket);
      if (ticketId <= 0) {
        continue;
      }

      final prefs = await SharedPreferences.getInstance();
      final reminderKey = _eventReminderKey(session, ticketId, stage);
      if (prefs.getBool(reminderKey) == true) {
        continue;
      }

      await _showEventReminderNotification(ticket, stage, now);
      await prefs.setBool(reminderKey, true);
      count++;
    }
    return count;
  }

  static String? _ticketReminderStage(
    Map<String, dynamic> ticket,
    DateTime now,
  ) {
    if (!_isReminderEligibleTicket(ticket)) {
      return null;
    }
    final startAt = _ticketEventStart(ticket);
    if (startAt == null || !startAt.isAfter(now)) {
      return null;
    }
    final timeUntil = startAt.difference(now);
    if (timeUntil <= const Duration(hours: 2)) {
      return 'soon';
    }
    if (timeUntil <= const Duration(hours: 24)) {
      return 'day';
    }
    return null;
  }

  static bool _isReminderEligibleTicket(Map<String, dynamic> ticket) {
    final status = (ticket['status'] ?? '').toString().trim().toUpperCase();
    if (status.contains('EXPIRED') ||
        status.contains('CANCEL') ||
        status.contains('FAILED') ||
        status.contains('REFUND') ||
        status.contains('USED') ||
        status.contains('VALIDATED')) {
      return false;
    }
    if (ticket['validated'] == true) {
      return false;
    }
    return true;
  }

  static int _ticketId(Map<String, dynamic> ticket) {
    final raw = ticket['id'];
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    if (raw is String) {
      return int.tryParse(raw) ?? 0;
    }
    return 0;
  }

  static DateTime? _ticketEventStart(Map<String, dynamic> ticket) {
    final event = ticket['event'];
    if (event is Map) {
      final raw = event['startTime'] ?? event['dateStart'] ?? event['date'];
      if (raw is String) {
        return DateTime.tryParse(raw)?.toLocal();
      }
    }
    final raw = ticket['startTime'];
    if (raw is String) {
      return DateTime.tryParse(raw)?.toLocal();
    }
    return null;
  }

  static String _ticketEventName(Map<String, dynamic> ticket) {
    final event = ticket['event'];
    if (event is Map) {
      final name = event['name']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        return name;
      }
    }
    return 'Tu evento';
  }

  static String _ticketEventLocation(Map<String, dynamic> ticket) {
    final event = ticket['event'];
    if (event is Map) {
      final site = event['site'];
      if (site is Map) {
        final siteName = site['name']?.toString().trim();
        final city = (site['city'] ?? site['ubication'])?.toString().trim();
        final parts = [
          if (siteName != null && siteName.isNotEmpty) siteName,
          if (city != null && city.isNotEmpty) city,
        ];
        if (parts.isNotEmpty) {
          return parts.join(' · ');
        }
      }
    }
    return 'Carivent';
  }

  static String _formatReminderDateTime(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$day/$month · $hour:$minute';
  }

  static String _eventReminderKey(
    SessionSnapshot session,
    int ticketId,
    String stage,
  ) {
    final scope = session.userId?.toString() ?? session.email ?? 'unknown';
    return '$_eventReminderKeyPrefix$scope-$ticketId-$stage';
  }

  static Future<void> _showEventReminderNotification(
    Map<String, dynamic> ticket,
    String stage,
    DateTime now,
  ) async {
    final ticketId = _ticketId(ticket);
    final startAt = _ticketEventStart(ticket);
    if (ticketId <= 0 || startAt == null) {
      return;
    }

    final eventName = _ticketEventName(ticket);
    final location = _ticketEventLocation(ticket);
    final title = stage == 'soon'
        ? 'Tu evento empieza pronto'
        : 'Tu evento se acerca';
    final body = stage == 'soon'
        ? '$eventName empieza en menos de 2 horas. $location · ${_formatReminderDateTime(startAt)}'
        : '$eventName ocurre en menos de 24 horas. $location · ${_formatReminderDateTime(startAt)}';

    await showPlainNotification(
      id: 800000 + (ticketId * 10) + (stage == 'soon' ? 2 : 1),
      title: title,
      body: body,
      payload: jsonEncode({
        'ticketId': ticketId,
        'type': 'EVENT_REMINDER',
        'stage': stage,
      }),
    );
  }

  static Future<void> _showSystemNotification(
    Map<String, dynamic> notification,
  ) async {
    final id = _notificationId(notification);
    if (id <= 0) {
      return;
    }

    final title = _notificationTitle(notification);
    final message = _notificationMessage(notification);
    await showPlainNotification(
      id: id,
      title: title,
      body: message,
      payload: jsonEncode({
        'notificationId': id,
        'type': notification['type']?.toString(),
      }),
    );
  }

  static Future<void> _showSummaryNotification(int count) async {
    await ensureInitialized();
    await _localNotifications.show(
      id: 999001,
      title: 'Tienes $count notificaciones nuevas',
      body: 'Abre Carivent para ver los detalles.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          notificationChannelId,
          notificationChannelName,
          channelDescription: notificationChannelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
          styleInformation: const BigTextStyleInformation(
            'Abre Carivent para revisar tus compras, tickets y avisos recientes.',
          ),
          tag: _summaryNotificationTag,
        ),
      ),
      payload: '{"summary":true}',
    );
  }

  static Future<void> showPlainNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    Importance importance = Importance.max,
    Priority priority = Priority.high,
  }) async {
    if (!_isSupported) {
      return;
    }
    await ensureInitialized();
    await _localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          notificationChannelId,
          notificationChannelName,
          channelDescription: notificationChannelDescription,
          importance: importance,
          priority: priority,
          icon: '@mipmap/ic_launcher',
          styleInformation: BigTextStyleInformation(body),
          category: AndroidNotificationCategory.status,
        ),
      ),
      payload: payload,
    );
  }

  static int _notificationId(Map<String, dynamic> notification) {
    final raw = notification['id'];
    if (raw is int) {
      return raw;
    }
    if (raw is num) {
      return raw.toInt();
    }
    if (raw is String) {
      return int.tryParse(raw) ?? 0;
    }
    return 0;
  }

  static String _notificationTitle(Map<String, dynamic> notification) {
    final title = notification['title']?.toString().trim() ?? '';
    if (title.isNotEmpty) {
      return title;
    }
    return 'Nueva actividad en Carivent';
  }

  static String _notificationMessage(Map<String, dynamic> notification) {
    final message = notification['message']?.toString().trim() ?? '';
    if (message.isNotEmpty) {
      return message;
    }
    return 'Tienes una nueva notificación pendiente.';
  }
}
