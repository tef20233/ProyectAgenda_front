import 'dart:convert';

import 'package:electiva_movil/core/session/session_snapshot.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SessionStorage {
  static const _sessionKey = 'session_v1';
  static const _legacyTokenKey = 'auth_token';

  Future<SessionSnapshot?> readSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);

    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final snapshot = SessionSnapshot.fromJson(decoded);
          if (snapshot.token.isNotEmpty) {
            return snapshot;
          }
        }
      } catch (_) {}
    }

    final legacyToken = prefs.getString(_legacyTokenKey);
    if (legacyToken != null && legacyToken.trim().isNotEmpty) {
      return SessionSnapshot(token: legacyToken.trim());
    }
    return null;
  }

  Future<void> writeSession(SessionSnapshot snapshot) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(snapshot.toJson()));
    await prefs.remove(_legacyTokenKey);
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    await prefs.remove(_legacyTokenKey);
  }
}