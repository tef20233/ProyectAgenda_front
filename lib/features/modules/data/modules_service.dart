import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/utils/json_extractors.dart';

class PagedResult {
  PagedResult({
    required this.items,
    required this.page,
    required this.limit,
    required this.total,
    required this.totalPages,
    required this.message,
  });

  final List<Map<String, dynamic>> items;
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final String message;
}

class ModulesService {
  Future<PagedResult> getSites({
    int page = 1,
    int limit = 10,
    bool all = true,
  }) {
    return _getPaged('/sites/get-sites', page: page, limit: limit, all: all);
  }

  Future<Map<String, dynamic>> createSite(Map<String, dynamic> body) {
    return _createSiteWithCompatibility('/sites/create-site', body);
  }

  Future<Map<String, dynamic>> updateSite(int id, Map<String, dynamic> body) {
    return _updateSiteWithCompatibility('/sites/update-site/$id', body);
  }

  Future<void> deleteSite(int id) {
    return _delete('/sites/delete-site/$id');
  }

  Future<PagedResult> getEvents({
    int page = 1,
    int limit = 10,
    bool all = true,
  }) {
    return _getPaged('/events/get-events', page: page, limit: limit, all: all);
  }

  Future<Map<String, dynamic>> createEvent(Map<String, dynamic> body) {
    return _create('/events/create-event', body);
  }

  Future<Map<String, dynamic>> updateEvent(int id, Map<String, dynamic> body) {
    return _update('/events/update-event/$id', body);
  }

  Future<void> deleteEvent(int id) {
    return _delete('/events/delete-event/$id');
  }

  Future<Map<String, dynamic>> createAgenda(Map<String, dynamic> body) {
    return _create('/agendas/create-agenda', body);
  }

  Future<Map<String, dynamic>> updateAgenda(int id, Map<String, dynamic> body) {
    return _update('/agendas/update-agenda/$id', body);
  }

  Future<void> deleteAgenda(int id) {
    return _delete('/agendas/delete-agenda/$id');
  }

  Future<PagedResult> getTickets({
    int page = 1,
    int limit = 10,
    bool all = true,
    int? eventId,
    String? status,
  }) {
    return _getPaged(
      '/tickets/get-tickets',
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        ...?(eventId == null ? null : {'eventId': eventId}),
        ...?(status == null ? null : {'status': status}),
      },
    );
  }

  Future<Map<String, dynamic>> createTicket({
    required int eventId,
    int quantity = 1,
    String? promotionCode,
    String currency = 'COP',
  }) {
    return _create('/tickets/create-ticket', {
      'eventId': eventId,
      'quantity': quantity,
      'currency': currency,
      if (promotionCode != null && promotionCode.trim().isNotEmpty)
        'promotionCode': promotionCode.trim(),
    });
  }

  Future<Map<String, dynamic>> validateTicket({required String codeQr}) {
    return _update('/tickets/validate-ticket/$codeQr', const {});
  }

Future<Map<String, dynamic>> cancelTicket(int id) {
    return _update('/tickets/cancel-ticket/$id', const {});
  }

  Future<void> deleteTicket(int id) {
    return _delete('/tickets/delete-ticket/$id');
  }

  Future<Map<String, dynamic>> getTicketCapacity(int eventId) {
    return _getMap('/tickets/get-capacity/$eventId');
  }

  Future<Map<String, dynamic>> getEventCapacity(int eventId) {
    return _getMap('/events/get-capacity/$eventId');
  }

  Future<Map<String, dynamic>> getPublicEventCapacity(int eventId) async {
    try {
      return await _getMap('/public/events/$eventId/capacity');
    } on ApiException catch (error) {
      if (error.statusCode == 404 ||
          error.statusCode == 401 ||
          error.statusCode == 403) {
        return _getMap('/events/get-capacity/$eventId');
      }
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> getAttendees(int eventId) {
    return _getList('/tickets/get-attendees/$eventId');
  }

  Future<PagedResult> getNotifications({
    int page = 1,
    int limit = 10,
    bool all = true,
    int? userId,
    bool? onlyUnread,
  }) {
    return _getPaged(
      '/notifications/get-notifications',
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        ...?(userId == null ? null : {'userId': userId}),
        ...?(onlyUnread == null ? null : {'onlyUnread': onlyUnread}),
      },
    );
  }

  Future<Map<String, dynamic>> createNotification({
    required String title,
    required String message,
    required int userId,
  }) {
    return _create('/notifications/create-notification', {
      'title': title.trim(),
      'message': message.trim(),
      'userId': userId,
    });
  }

  Future<Map<String, dynamic>> markNotificationAsRead(int id) {
    return _update('/notifications/mark-notification-as-read/$id', const {});
  }

  Future<Map<String, dynamic>> broadcastPromotion({
    required String title,
    required String message,
    int? eventId,
  }) {
    return _create('/notifications/broadcast-promotion', {
      'title': title.trim(),
      'message': message.trim(),
      if (eventId case final value?) 'eventId': value,
    });
  }

  Future<Map<String, dynamic>> broadcastEvent({
    required String title,
    required String message,
    required int eventId,
  }) {
    return _create('/notifications/broadcast-event', {
      'title': title.trim(),
      'message': message.trim(),
      'eventId': eventId,
    });
  }

  Future<PagedResult> getSurveys({
    int page = 1,
    int limit = 10,
    bool all = true,
    int? eventId,
  }) {
    return _getPaged(
      '/surveys/get-surveys',
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        ...?(eventId == null ? null : {'eventId': eventId}),
      },
    );
  }

  Future<PagedResult> getSurveyResponses({
    int page = 1,
    int limit = 10,
    bool all = true,
    int? surveyId,
  }) {
    return _getPaged(
      '/surveys/get-survey-responses',
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        ...?(surveyId == null ? null : {'surveyId': surveyId}),
      },
    );
  }

  Future<Map<String, dynamic>> createSurvey({
    required String titleSurvey,
    required int eventId,
  }) {
    return _create('/surveys/create-survey', {
      'titleSurvey': titleSurvey.trim(),
      'eventId': eventId,
    });
  }

  Future<Map<String, dynamic>> createSurveyResponse({
    required int surveyId,
    required int stars,
    String? comment,
  }) {
    return _create('/surveys/create-survey-response', {
      'surveyId': surveyId,
      'stars': stars,
      if (comment != null && comment.trim().isNotEmpty)
        'comment': comment.trim(),
    });
  }

  Future<Map<String, dynamic>> runLifecycleJobs() {
    return _create('/events/run-automation-jobs', const {});
  }

  Future<List<Map<String, dynamic>>> getAgendas({
    int page = 1,
    int limit = 50,
    bool all = true,
    int? eventId,
  }) {
    return _getList(
      '/agendas/get-agendas',
      queryParameters: {
        'page': page,
        'limit': limit,
        'all': all,
        if (eventId case final value?) 'eventId': value,
      },
    );
  }

  Future<List<Map<String, dynamic>>> getPublicAgendas({
    int page = 1,
    int limit = 50,
    bool all = true,
    int? eventId,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'limit': limit,
      'all': all,
      if (eventId case final value?) 'eventId': value,
    };
    try {
      return await _getList('/public/agendas', queryParameters: query);
    } on ApiException catch (error) {
      if (error.statusCode == 404 ||
          error.statusCode == 401 ||
          error.statusCode == 403) {
        return _getList('/public/get-agendas', queryParameters: query);
      }
      rethrow;
    }
  }

  Future<PagedResult> getPromotions({
    int page = 1,
    int limit = 10,
    bool all = true,
    int? eventId,
    bool? active,
  }) {
    return _getPaged(
      '/promotions/get-promotions',
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        if (eventId case final value?) 'eventId': value,
        if (active case final value?) 'active': value,
      },
    );
  }

  Future<Map<String, dynamic>> createPromotion(Map<String, dynamic> body) {
    return _create('/promotions/create-promotion', body);
  }

  Future<Map<String, dynamic>> updatePromotion(
    int id,
    Map<String, dynamic> body,
  ) {
    return _update('/promotions/update-promotion/$id', body);
  }

  Future<void> deletePromotion(int id) {
    return _delete('/promotions/delete-promotion/$id');
  }

  Future<PagedResult> getPayments({
    int page = 1,
    int limit = 10,
    bool all = true,
    int? userId,
    int? eventId,
  }) {
    return _getPaged(
      '/payments/get-payments',
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        if (userId case final value?) 'userId': value,
        if (eventId case final value?) 'eventId': value,
      },
    );
  }

  Future<Map<String, dynamic>> getPayment(int id) {
    return _getMap('/payments/get-payment/$id');
  }

  Future<Map<String, dynamic>> confirmPayment(int id) {
    return _update('/payments/confirm-payment/$id', const {});
  }

  Future<Map<String, dynamic>> failPayment(int id) {
    return _update('/payments/fail-payment/$id', const {});
  }

  Future<PagedResult> getRoles({
    int page = 1,
    int limit = 10,
    bool all = true,
  }) {
    return _getPaged('/security/get-roles', page: page, limit: limit, all: all);
  }

  Future<PagedResult> getPermissions({
    int page = 1,
    int limit = 10,
    bool all = true,
  }) {
    return _getPaged(
      '/security/get-permissions',
      page: page,
      limit: limit,
      all: all,
    );
  }

  Future<Map<String, dynamic>> createRole(String name) {
    return _create('/security/store-role', {'name': name.trim()});
  }

  Future<Map<String, dynamic>> updateRole({
    required int id,
    required String name,
  }) {
    return _update('/security/update-role/$id', {'name': name.trim()});
  }

  Future<void> deleteRole(int id) {
    return _delete('/security/delete-role/$id');
  }

  Future<Map<String, dynamic>> createPermission({
    required String name,
    required String type,
  }) {
    return _create('/security/create-permission', {
      'name': name.trim(),
      'type': type.trim().toUpperCase(),
    });
  }

  Future<Map<String, dynamic>> assignPermissionsToRole({
    required int roleId,
    required List<int> permissionIds,
  }) {
    return _create('/security/assign-permission-to-role', {
      'roleId': roleId,
      'permissionIds': permissionIds,
    });
  }

  Future<PagedResult> _getPaged(
    String path, {
    required int page,
    required int limit,
    required bool all,
    Map<String, dynamic>? extraQuery,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'limit': limit,
      'all': all,
      ...?extraQuery,
    };

    final response = await ApiClient.instance.get(path, queryParameters: query);
    _throwIfBackendRejected(response.data);

    final root = findFirstMap(response.data);
    final message = findMessage(root) ?? 'Consulta exitosa';
    final dataSection = root['data'];
    final dataMap = dataSection is Map
        ? Map<String, dynamic>.from(dataSection)
        : <String, dynamic>{};
    final list = findFirstList(dataMap);
    final paginationRaw = dataMap['pagination'];
    final pagination = paginationRaw is Map
        ? Map<String, dynamic>.from(paginationRaw)
        : <String, dynamic>{};

    return PagedResult(
      items: list
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList(),
      page: _asInt(pagination['page']) ?? page,
      limit: _asInt(pagination['limit']) ?? limit,
      total: _asInt(pagination['total']) ?? list.length,
      totalPages: _asInt(pagination['totalPages']) ?? 1,
      message: message,
    );
  }

  Future<Map<String, dynamic>> _create(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await ApiClient.instance.post(path, data: body);
    _throwIfBackendRejected(response.data);
    return _extractMapResult(response.data);
  }

  Future<Map<String, dynamic>> _createSiteWithCompatibility(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      return await _create(path, body);
    } on ApiException catch (error) {
      if (!_shouldRetrySiteWithoutImage(error, body)) {
        rethrow;
      }

      final fallbackBody = Map<String, dynamic>.from(body)..remove('imageUrl');
      final result = await _create(path, fallbackBody);
      return _attachSiteImageCompatibilityWarning(result);
    }
  }

  Future<Map<String, dynamic>> _updateSiteWithCompatibility(
    String path,
    Map<String, dynamic> body,
  ) async {
    try {
      return await _update(path, body);
    } on ApiException catch (error) {
      if (!_shouldRetrySiteWithoutImage(error, body)) {
        rethrow;
      }

      final fallbackBody = Map<String, dynamic>.from(body)..remove('imageUrl');
      final result = await _update(path, fallbackBody);
      return _attachSiteImageCompatibilityWarning(result);
    }
  }

  Future<Map<String, dynamic>> _update(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await ApiClient.instance.put(path, data: body);
    _throwIfBackendRejected(response.data);
    return _extractMapResult(response.data);
  }

  Future<void> _delete(String path) async {
    await ApiClient.instance.delete(path);
  }

  Future<Map<String, dynamic>> _getMap(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await ApiClient.instance.get(
      path,
      queryParameters: queryParameters,
    );
    _throwIfBackendRejected(response.data);
    final root = findFirstMap(response.data);
    final data = root['data'];
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is List && data.isNotEmpty) {
      final first = findFirstMap(data.first);
      if (first.isNotEmpty) {
        return first;
      }
    }
    return root;
  }

  Future<List<Map<String, dynamic>>> _getList(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await ApiClient.instance.get(
      path,
      queryParameters: queryParameters,
    );
    _throwIfBackendRejected(response.data);
    final root = findFirstMap(response.data);
    final data = root['data'];
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    if (data is Map) {
      final list = findFirstList(data);
      return list
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    final list = findFirstList(root);
    return list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Map<String, dynamic> _extractMapResult(dynamic responseData) {
    if (responseData is Map) {
      final data = responseData['data'];
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      final map = Map<String, dynamic>.from(responseData);
      if (data != null && data is! Map) {
        map['__rawData'] = data;
      }
      return map;
    }
    throw ApiException(
      'Respuesta inesperada del backend.',
      details: responseData,
    );
  }

  void _throwIfBackendRejected(dynamic responseData) {
    if (responseData is! Map) {
      return;
    }
    final root = Map<String, dynamic>.from(responseData);
    final success = root['success'];
    final status = _asInt(root['status']);
    if (success == false || (status != null && status >= 400)) {
      throw ApiException(
        _extractBackendMessage(root),
        statusCode: status,
        details: responseData,
      );
    }
  }

  String _extractBackendMessage(Map<String, dynamic> root) {
    final rawMessage = root['message']?.toString().trim();
    final baseMessage = rawMessage == null || rawMessage.isEmpty
        ? 'El backend rechazo la solicitud.'
        : rawMessage;
    final data = root['data'];
    if (data is List && data.isNotEmpty) {
      final details = data
          .whereType<Map>()
          .map((entry) {
            final field = entry['field']?.toString().trim();
            final message = entry['message']?.toString().trim();
            if (message == null || message.isEmpty) {
              return null;
            }
            if (field == null || field.isEmpty) {
              return message;
            }
            return '$field: $message';
          })
          .whereType<String>()
          .toList();
      if (details.isNotEmpty) {
        return '$baseMessage. ${details.join(' | ')}';
      }
    }
    return baseMessage;
  }

  int? _asInt(dynamic value) {
    if (value is int) {
      return value;
    }
    if (value is String) {
      return int.tryParse(value);
    }
    if (value is num) {
      return value.toInt();
    }
    return null;
  }

  bool _shouldRetrySiteWithoutImage(
    ApiException error,
    Map<String, dynamic> body,
  ) {
    if (!body.containsKey('imageUrl')) {
      return false;
    }

    final imageValue = body['imageUrl'];
    if (imageValue == null) {
      return false;
    }
    if (imageValue is String && imageValue.trim().isEmpty) {
      return false;
    }

    final message = error.message.toLowerCase();
    if (message.contains('imageurl') && message.contains('campo no permitido')) {
      return true;
    }

    final details = error.details;
    if (details is! Map) {
      return false;
    }

    final data = details['data'];
    if (data is! List) {
      return false;
    }

    return data.whereType<Map>().any((entry) {
      final field = entry['field']?.toString().trim().toLowerCase();
      final fieldMessage = entry['message']?.toString().trim().toLowerCase();
      return field == 'imageurl' && fieldMessage == 'campo no permitido';
    });
  }

  Map<String, dynamic> _attachSiteImageCompatibilityWarning(
    Map<String, dynamic> result,
  ) {
    final next = Map<String, dynamic>.from(result);
    next['__imageUrlOmitted'] = true;
    next['__compatWarning'] =
        'El sitio se guardo, pero Railway todavia no acepta imageUrl para venues.';
    return next;
  }
}
