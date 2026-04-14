class SessionSnapshot {
  SessionSnapshot({
    required this.token,
    this.userId,
    this.roleId,
    this.name,
    this.email,
    this.role,
    this.emailVerified,
    this.emailVerifiedAt,
    Set<String>? permissions,
  }) : permissions = permissions ?? <String>{};

  final String token;
  final int? userId;
  final int? roleId;
  final String? name;
  final String? email;
  final String? role;
  final bool? emailVerified;
  final DateTime? emailVerifiedAt;
  final Set<String> permissions;

  bool get isSuperUser {
    if (roleId == 1) {
      return true;
    }
    final value = (role ?? '').trim().toLowerCase();
    return value == 'admin';
  }

  bool hasPermission(String permission) {
    if (isSuperUser) {
      return true;
    }
    return permissions.contains(permission.trim().toUpperCase());
  }

  Map<String, dynamic> toJson() {
    return {
      'token': token,
      'userId': userId,
      'roleId': roleId,
      'name': name,
      'email': email,
      'role': role,
      'emailVerified': emailVerified,
      'emailVerifiedAt': emailVerifiedAt?.toUtc().toIso8601String(),
      'permissions': permissions.toList()..sort(),
    };
  }

  factory SessionSnapshot.fromJson(Map<String, dynamic> json) {
    final permissionValues = (json['permissions'] is List)
        ? (json['permissions'] as List)
              .whereType<String>()
              .map((value) => value.trim().toUpperCase())
              .where((value) => value.isNotEmpty)
              .toSet()
        : <String>{};

    return SessionSnapshot(
      token: (json['token'] ?? '').toString(),
      userId: _asInt(json['userId']),
      roleId: _asInt(json['roleId']),
      name: json['name']?.toString(),
      email: json['email']?.toString(),
      role: json['role']?.toString(),
      emailVerified: _asBool(json['emailVerified']),
      emailVerifiedAt: _asDate(json['emailVerifiedAt']),
      permissions: permissionValues,
    );
  }

  static int? _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  static bool? _asBool(dynamic value) {
    if (value is bool) {
      return value;
    }
    if (value is String) {
      final v = value.trim().toLowerCase();
      if (v == 'true') {
        return true;
      }
      if (v == 'false') {
        return false;
      }
    }
    if (value is num) {
      if (value == 1) {
        return true;
      }
      if (value == 0) {
        return false;
      }
    }
    return null;
  }

  static DateTime? _asDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}
