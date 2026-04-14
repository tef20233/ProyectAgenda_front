class EventItem {
  EventItem({
    required this.id,
    required this.name,
    this.type,
    this.status,
    this.description,
    this.startTime,
    this.endTime,
  });

  final int id;
  final String name;
  final String? type;
  final String? status;
  final String? description;
  final DateTime? startTime;
  final DateTime? endTime;

  factory EventItem.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic value) {
      if (value is int) {
        return value;
      }
      if (value is String) {
        return int.tryParse(value) ?? 0;
      }
      return 0;
    }

    DateTime? parseDate(dynamic value) {
      if (value is String) {
        return DateTime.tryParse(value);
      }
      return null;
    }

    return EventItem(
      id: parseInt(json['id']),
      name: (json['name'] ?? 'Sin nombre').toString(),
      type: json['type']?.toString(),
      status: json['status']?.toString(),
      description: json['description']?.toString(),
      startTime: parseDate(json['startTime']),
      endTime: parseDate(json['endTime']),
    );
  }
}