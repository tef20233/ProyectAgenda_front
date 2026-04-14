import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/notifications/app_notification_service.dart';
import 'package:electiva_movil/core/session/session_snapshot.dart';
import 'package:electiva_movil/core/session/session_storage.dart';
import 'package:flutter/foundation.dart';

class SessionController extends ChangeNotifier {
  SessionController(this._storage) {
    ApiClient.instance.onUnauthorized = markSessionExpired;
  }

  final SessionStorage _storage;
  SessionSnapshot? _session;
  bool _isReady = false;
  bool _isSessionExpired = false;

  bool get isReady => _isReady;
  bool get isSessionExpired => _isSessionExpired;
  bool get isAuthenticated {
    if (_isSessionExpired) {
      return false;
    }
    final token = _session?.token;
    return token != null && token.isNotEmpty;
  }

  String? get token => _session?.token;
  SessionSnapshot? get session => _session;
  String get displayName => _session?.name?.trim().isNotEmpty == true
      ? _session!.name!.trim()
      : (_session?.email ?? 'Usuario');
  String get role => _session?.role ?? 'guest';
  int? get roleId => _session?.roleId;
  bool get isAdmin => _session?.isSuperUser == true;
  Set<String> get permissions => _session?.permissions ?? <String>{};

  bool hasPermission(String permission) {
    final current = _session;
    if (current == null) {
      return false;
    }
    return current.hasPermission(permission);
  }

  Future<void> _runNotificationSideEffect(
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint('Notification side effect failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  Future<void> loadSession() async {
    try {
      _session = await _storage.readSession();
      ApiClient.instance.setAuthToken(_session?.token);
      _isSessionExpired = false;
      await _runNotificationSideEffect(() {
        return AppNotificationService.handleSessionChanged(
          _session,
          seedExisting: true,
        );
      });
    } catch (_) {
      _session = null;
      ApiClient.instance.setAuthToken(null);
      _isSessionExpired = false;
      await _runNotificationSideEffect(() {
        return AppNotificationService.handleLogout(null);
      });
    } finally {
      _isReady = true;
      notifyListeners();
    }
  }

  Future<void> saveSession(SessionSnapshot snapshot) async {
    _session = snapshot;
    _isSessionExpired = false;
    ApiClient.instance.setAuthToken(snapshot.token);
    await _storage.writeSession(snapshot);
    await _runNotificationSideEffect(() {
      return AppNotificationService.handleSessionChanged(
        snapshot,
        seedExisting: true,
      );
    });
    notifyListeners();
  }

  Future<void> clearSession({bool expired = false}) async {
    final previousSession = _session;
    await _runNotificationSideEffect(() {
      return AppNotificationService.handleLogout(previousSession);
    });
    await _storage.clearSession();
    _session = null;
    _isSessionExpired = expired;
    ApiClient.instance.setAuthToken(null);
    notifyListeners();
  }

  Future<void> markSessionExpired() async {
    if (_session == null && _isSessionExpired) {
      return;
    }
    await clearSession(expired: true);
  }
}
