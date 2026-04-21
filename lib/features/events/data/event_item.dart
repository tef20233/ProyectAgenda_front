import 'package:intl/intl.dart';

class EventSite {
  const EventSite({
    this.id,
    this.name,
    this.address,
    this.city,
    this.lat,
    this.lng,
    this.mapsUrl,
  });

  final int? id;
  final String? name;
  final String? address;
  final String? city;
  final double? lat;
  final double? lng;
  final String? mapsUrl;

  factory EventSite.fromJson(Map<String, dynamic> json) {
    double? parseDouble(dynamic v) {
      if (v is num) return v.toDouble();
      if (v is String) return double.tryParse(v);
      return null;
    }

    return EventSite(
      id: json['id'] is int ? json['id'] : int.tryParse('${json['id'] ?? ''}'),
      name: json['name']?.toString(),
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      lat: parseDouble(json['lat']),
      lng: parseDouble(json['lng']),
      mapsUrl: json['mapsUrl']?.toString(),
    );
  }

  String get displayName {
    if (name != null && city != null) return '$name · $city';
    return name ?? city ?? '';
  }
}

class EventItem {
  EventItem({
    required this.id,
    required this.name,
    this.type,
    this.status,
    this.description,
    this.startTime,
    this.endTime,
    this.imageUrl,
    this.blurHash,
    this.category,
    this.price,
    this.currency = 'COP',
    this.capacity,
    this.soldTickets,
    this.site,
  });

  final int id;
  final String name;
  final String? type;
  final String? status;
  final String? description;
  final DateTime? startTime;
  final DateTime? endTime;
  final String? imageUrl;
  final String? blurHash;
  final String? category;
  final double? price;
  final String currency;
  final int? capacity;
  final int? soldTickets;
  final EventSite? site;

  // ── Computed helpers ───────────────────────────────────────────────────────

  bool get isFree => price == null || price == 0;

  String get formattedPrice {
    if (isFree) return 'Gratis';
    final fmt = NumberFormat.compactCurrency(
      locale: 'es_CO',
      symbol: 'COP ',
      decimalDigits: 0,
    );
    return fmt.format(price);
  }

  String get formattedDate {
    if (startTime == null) return '';
    return DateFormat('d MMM', 'es').format(startTime!);
  }

  String get formattedTime {
    if (startTime == null) return '';
    return DateFormat('HH:mm', 'es').format(startTime!);
  }

  String get formattedDateFull {
    if (startTime == null) return 'Fecha por confirmar';
    return DateFormat("d 'de' MMMM, HH:mm", 'es').format(startTime!);
  }

  double get occupancyRate {
    if (capacity == null || capacity == 0) return 0;
    return ((soldTickets ?? 0) / capacity!).clamp(0.0, 1.0);
  }

  bool get isConfirmed =>
      (status ?? '').toUpperCase() == 'CONFIRMED';

  bool get isCancelled =>
      (status ?? '').toUpperCase() == 'CANCELLED';

  // ── Parsing ────────────────────────────────────────────────────────────────

  factory EventItem.fromJson(Map<String, dynamic> json) {
    int parseInt(dynamic value) {
      if (value is int) return value;
      if (value is String) return int.tryParse(value) ?? 0;
      return 0;
    }

    double? parseDouble(dynamic value) {
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value);
      return null;
    }

    DateTime? parseDate(dynamic value) {
      if (value is String) return DateTime.tryParse(value)?.toLocal();
      return null;
    }

    EventSite? parseSite(dynamic value) {
      if (value is Map<String, dynamic>) return EventSite.fromJson(value);
      if (value is Map) {
        return EventSite.fromJson(Map<String, dynamic>.from(value));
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
      imageUrl: json['imageUrl']?.toString(),
      blurHash: json['blurHash']?.toString(),
      category: (json['category'] ?? json['type'])?.toString(),
      price: parseDouble(json['price'] ?? json['ticketPrice']),
      currency: json['currency']?.toString() ?? 'COP',
      capacity: json['capacity'] is int
          ? json['capacity']
          : int.tryParse('${json['capacity'] ?? ''}'),
      soldTickets: json['soldTickets'] is int
          ? json['soldTickets']
          : int.tryParse('${json['soldTickets'] ?? ''}'),
      site: parseSite(json['site'] ?? json['venue']),
    );
  }
}
