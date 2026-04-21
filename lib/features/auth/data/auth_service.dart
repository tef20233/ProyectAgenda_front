import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/session/session_snapshot.dart';
import 'package:electiva_movil/core/utils/json_extractors.dart';
import 'package:electiva_movil/features/security/data/security_service.dart';

class AuthLoginResult {
  AuthLoginResult({required this.session, required this.message});

  final SessionSnapshot session;
  final String message;
}

class AuthService {
  AuthService({SecurityService? securityService})
    : _securityService = securityService ?? SecurityService();

  final SecurityService _securityService;

  Future<String> login({
    required String email,
    required String password,
  }) async {
    final result = await loginAndResolveSession(
      email: email,
      password: password,
    );
    return result.session.token;
  }

  Future<AuthLoginResult> loginAndResolveSession({
    required String email,
    required String password,
  }) async {
    final response = await ApiClient.instance.post(
      '/auth/login',
      data: {'email': email.trim(), 'password': password},
    );

    final token = findStringByKeys(response.data, {
      'token',
      'accesstoken',
      'access_token',
      'jwt',
    });

    if (token == null || token.isEmpty) {
      throw ApiException(
        'El backend no retorno un token en la respuesta de login.',
        details: response.data,
      );
    }

    final userMap = _extractUserMap(response.data);
    final roleName = _extractRoleName(userMap);
    final roleId = _extractRoleId(userMap);
    final userPermissions = _extractPermissions(response.data);
    final resolvedPermissions = userPermissions.isNotEmpty
        ? userPermissions
        : await _securityService.resolvePermissionsForRole(
            role: roleName,
            roleId: roleId,
            token: token,
          );

    final session = SessionSnapshot(
      token: token,
      userId: _asInt(userMap['id']),
      roleId: roleId,
      name: userMap['name']?.toString(),
      email: userMap['email']?.toString(),
      role: roleName,
      emailVerified: _asBool(userMap['emailVerified']),
      emailVerifiedAt: _asDate(userMap['emailVerifiedAt']),
      permissions: resolvedPermissions,
    );

    return AuthLoginResult(
      session: session,
      message: findMessage(response.data) ?? 'Login exitoso',
    );
  }

  Future<String> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await ApiClient.instance.post(
      '/auth/register',
      data: {'name': name.trim(), 'email': email.trim(), 'password': password},
    );
    return findMessage(response.data) ?? 'Registro exitoso';
  }

  Future<String> requestEmailVerification({required String email}) async {
    final response = await ApiClient.instance.post(
      '/auth/request-email-verification',
      data: {'email': email.trim()},
    );
    return findMessage(response.data) ?? 'Solicitud enviada';
  }

  Future<String> resendEmailVerification({required String email}) async {
    final response = await ApiClient.instance.post(
      '/auth/resend-email-verification',
      data: {'email': email.trim()},
    );
    return findMessage(response.data) ?? 'Reenvio solicitado';
  }

  Future<String> verifyEmail({required String token}) async {
    final response = await ApiClient.instance.post(
      '/auth/verify-email',
      data: {'token': token.trim()},
    );
    return findMessage(response.data) ?? 'Correo verificado';
  }

  Future<String> requestPasswordReset({required String email}) async {
    final response = await ApiClient.instance.post(
      '/auth/request-password-reset',
      data: {'email': email.trim()},
    );
    return findMessage(response.data) ?? 'Solicitud enviada';
  }

  Future<String> resetPassword({
    required String token,
    required String newPassword,
  }) async {
    final response = await ApiClient.instance.post(
      '/auth/reset-password',
      data: {'token': token.trim(), 'newPassword': newPassword},
    );
    return findMessage(response.data) ?? 'Password actualizada';
  }

  Future<void> logout({required String token}) async {
    await ApiClient.instance.post('/auth/logout', data: {'token': token});
  }

  Future<String> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    final response = await ApiClient.instance.post(
      '/auth/change-password',
      data: {
        'oldPassword': oldPassword,
        'newPassword': newPassword,
      },
    );
    return findMessage(response.data) ?? 'Contraseña actualizada con éxito';
  }

  Future<String> requestPasswordChangeCode({required String emailOrUser}) async {
    final response = await ApiClient.instance.post(
      '/auth/request-change-password',
      data: {}, // Handled by authMiddleware via current session token
    );
    return findMessage(response.data) ?? 'Código de verificación enviado al correo';
  }

  Future<String> verifyPasswordChange({
    required String code,
    required String newPassword,
  }) async {
    final response = await ApiClient.instance.post(
      '/auth/confirm-change-password',
      data: {
        'code': code.trim(),
        'newPassword': newPassword,
      },
    );
    return findMessage(response.data) ?? 'Contraseña actualizada correctamente';
  }

  Map<String, dynamic> _extractUserMap(dynamic responseData) {
    if (responseData is Map) {
      final data = responseData['data'];
      if (data is Map) {
        final user = data['user'];
        if (user is Map) {
          return Map<String, dynamic>.from(user);
        }
      }
    }
    return <String, dynamic>{};
  }

  Set<String> _extractPermissions(dynamic responseData) {
    if (responseData is Map) {
      final data = responseData['data'];
      if (data is Map) {
        final user = data['user'];
        if (user is Map) {
          final permissionRaw = user['permissions'];
          if (permissionRaw is List) {
            final values = <String>{};
            for (final item in permissionRaw) {
              if (item is String) {
                final normalized = item.trim().toUpperCase();
                if (normalized.isNotEmpty) {
                  values.add(normalized);
                }
                continue;
              }
              if (item is Map) {
                final name = item['name']?.toString().trim().toUpperCase();
                if (name != null && name.isNotEmpty) {
                  values.add(name);
                }
              }
            }
            if (values.isNotEmpty) {
              return values;
            }
          }

          final permissions = findStringSetByKeys(user, {
            'permissions',
            'permissionnames',
            'permission_names',
          });
          if (permissions.isNotEmpty) {
            return permissions;
          }
        }
      }
    }
    return <String>{};
  }

  String? _extractRoleName(Map<String, dynamic> userMap) {
    final rawRole = userMap['role'];
    if (rawRole is String && rawRole.trim().isNotEmpty) {
      return rawRole.trim();
    }
    if (rawRole is Map) {
      final value = rawRole['name'];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  int? _extractRoleId(Map<String, dynamic> userMap) {
    final direct = _asInt(userMap['roleId']);
    if (direct != null) {
      return direct;
    }
    final rawRole = userMap['role'];
    if (rawRole is Map) {
      return _asInt(rawRole['id']);
    }
    return null;
  }

  int? _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is String) {
      return int.tryParse(value);
    }
    return null;
  }

  bool? _asBool(dynamic value) {
    if (value is bool) {
      return value;
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true') {
        return true;
      }
      if (normalized == 'false') {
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

  DateTime? _asDate(dynamic value) {
    if (value is String) {
      return DateTime.tryParse(value)?.toLocal();
    }
    return null;
  }
}
