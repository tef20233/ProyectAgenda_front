import 'package:electiva_movil/core/network/api_client.dart';
import 'package:electiva_movil/core/utils/json_extractors.dart';
import 'package:electiva_movil/features/events/data/event_item.dart';

class EventsService {
  Future<List<EventItem>> getEvents() async {
    final response = await ApiClient.instance.get(
      '/events/get-events',
      queryParameters: {
        'all': true,
      },
    );

    final list = findFirstList(response.data);

    final items = list
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .map(EventItem.fromJson)
        .toList();

    return items;
  }
}