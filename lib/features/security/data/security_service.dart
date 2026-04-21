import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/utils/json_extractors.dart';

class SecurityService {
  static const Set<String> _adminPermissionFallback = <String>{
    'READ_SITES',
    'CREATE_SITE',
    'UPDATE_SITE',
    'DELETE_SITE',
    'READ_EVENTS',
    'CREATE_EVENT',
    'UPDATE_EVENT',
    'DELETE_EVENT',
    'CREATE_AGENDA',
    'UPDATE_AGENDA',
    'DELETE_AGENDA',
    'READ_TICKETS',
    'CREATE_TICKET',
    'VALIDATE_TICKET',
    'READ_NOTIFICATIONS',
    'CREATE_NOTIFICATION',
    'UPDATE_NOTIFICATION',
    'READ_SURVEYS',
    'CREATE_SURVEY',
    'CREATE_SURVEY_RESPONSE',
    'READ_SURVEY_RESPONSES',
    'READ_ROLES',
    'CREATE_ROLE',
    'UPDATE_ROLE',
    'DELETE_ROLE',
    'READ_PERMISSIONS',
    'CREATE_PERMISSION',
    'ASSIGN_PERMISSION_TO_ROLE',
  };

  // Basic permissions every authenticated user gets when the backend
  // does not include permissions in the login response.
  static const Set<String> _userPermissionFallback = <String>{
    'READ_TICKETS',
    'CREATE_TICKET',
    'READ_NOTIFICATIONS',
    'CREATE_SURVEY_RESPONSE',
  };

  Future<Set<String>> getAllPermissionNames({String? token}) async {
    final authToken = token?.trim() ?? '';
    final response = await ApiClient.instance.get(
      '/security/get-permissions',
      queryParameters: {'all': true},
      headers: authToken.isNotEmpty
          ? <String, String>{'Authorization': 'Bearer $authToken'}
          : null,
    );

    final list = findFirstList(response.data);
    return list
        .whereType<Map>()
        .map((item) => item['name']?.toString().trim().toUpperCase())
        .whereType<String>()
        .where((item) => item.isNotEmpty)
        .toSet();
  }

  Future<Set<String>> resolvePermissionsForRole({
    String? role,
    int? roleId,
    String? token,
  }) async {
    final normalizedRole = (role ?? '').trim().toLowerCase();
    final isAdmin = roleId == 1 || normalizedRole == 'admin';
    final isSeedAdministrator = normalizedRole == 'administrator';

    if (isAdmin || isSeedAdministrator) {
      return _adminPermissionFallback;
    }

    return _userPermissionFallback;
  }
}
