import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/network/api_exception.dart';
import 'package:electiva_movil/core/utils/json_extractors.dart';
import 'package:electiva_movil/features/modules/data/modules_service.dart';

class PublicCatalogService {
  Future<PagedResult> getEvents({
    int page = 1,
    int limit = 20,
    bool all = true,
    bool allowProtectedFallback = false,
    String? status,
    String? type,
    String? search,
    String? dateFrom,
    String? dateTo,
    int? siteId,
  }) {
    return _getPublicPaged(
      publicCandidates: const ['/public/events', '/public/get-events'],
      protectedFallbackPath: allowProtectedFallback
          ? '/events/get-events'
          : null,
      page: page,
      limit: limit,
      all: all,
      extraQuery: {
        if (status != null) 'status': status,
        if (type != null) 'type': type,
        if (search != null && search.isNotEmpty) 'search': search,
        if (dateFrom != null) 'dateFrom': dateFrom,
        if (dateTo != null) 'dateTo': dateTo,
        if (siteId != null) 'siteId': siteId,
      },
    );
  }

  Future<PagedResult> getSites({
    int page = 1,
    int limit = 20,
    bool all = true,
    bool allowProtectedFallback = false,
  }) {
    return _getPublicPaged(
      publicCandidates: const ['/public/sites', '/public/get-sites'],
      protectedFallbackPath: allowProtectedFallback ? '/sites/get-sites' : null,
      page: page,
      limit: limit,
      all: all,
    );
  }

  Future<PagedResult> _getPublicPaged({
    required List<String> publicCandidates,
    required String? protectedFallbackPath,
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

    ApiException? lastApiError;
    Object? lastError;

    for (final path in publicCandidates) {
      try {
        final response = await ApiClient.instance.get(
          path,
          queryParameters: query,
        );
        return _parsePagedResult(response.data, page: page, limit: limit);
      } on ApiException catch (error) {
        lastApiError = error;
      } catch (error) {
        lastError = error;
      }
    }

    if (protectedFallbackPath != null) {
      try {
        final response = await ApiClient.instance.get(
          protectedFallbackPath,
          queryParameters: query,
        );
        return _parsePagedResult(response.data, page: page, limit: limit);
      } on ApiException catch (error) {
        lastApiError = error;
      } catch (error) {
        lastError = error;
      }
    }

    if (lastApiError != null) {
      throw lastApiError;
    }
    if (lastError != null) {
      throw ApiException(lastError.toString());
    }

    throw ApiException('No fue posible cargar el catalogo publico.');
  }

  PagedResult _parsePagedResult(
    dynamic responseData, {
    required int page,
    required int limit,
  }) {
    final root = findFirstMap(responseData);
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
}
