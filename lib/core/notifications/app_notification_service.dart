import 'package:electiva_movil/core/notifications/realtime_push_notification_service.dart';
import 'package:electiva_movil/core/notifications/system_notification_service.dart';
import 'package:electiva_movil/core/session/session_snapshot.dart';

class AppNotificationService {
  AppNotificationService._();

  static bool get usesRealtimePush =>
      RealtimePushNotificationService.isConfigured;

  static Future<void> ensureInitialized() async {
    if (usesRealtimePush) {
      await RealtimePushNotificationService.ensureInitialized();
      return;
    }
    await SystemNotificationService.ensureInitialized();
  }

  static Future<void> handleSessionChanged(
    SessionSnapshot? session, {
    bool seedExisting = true,
  }) async {
    if (usesRealtimePush) {
      await RealtimePushNotificationService.handleSessionChanged(session);
      await SystemNotificationService.handleReminderSessionChanged(session);
      return;
    }
    await SystemNotificationService.handleSessionChanged(
      session,
      seedExisting: seedExisting,
    );
  }

  static Future<void> handleLogout(SessionSnapshot? session) async {
    if (usesRealtimePush) {
      await RealtimePushNotificationService.handleLogout(session);
      await SystemNotificationService.stopReminderBackgroundSync();
      return;
    }
    await SystemNotificationService.stopBackgroundSync();
  }

  static Future<void> onAppResumed(SessionSnapshot? session) async {
    if (usesRealtimePush) {
      await RealtimePushNotificationService.handleSessionChanged(
        session,
        refreshOnly: true,
      );
      await SystemNotificationService.syncEventRemindersNow();
      return;
    }
    await SystemNotificationService.syncNow(seedExisting: false);
  }

  static Future<void> onAppBackgrounded(SessionSnapshot? session) async {
    if (usesRealtimePush) {
      if (session == null || session.token.trim().isEmpty) {
        return;
      }
      await SystemNotificationService.scheduleReminderWarmupSync();
      return;
    }
    if (session == null || session.token.trim().isEmpty) {
      return;
    }
    await SystemNotificationService.scheduleWarmupSync();
  }
}
