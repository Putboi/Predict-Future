class Station {
  const Station({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
    required this.isOnline,
    this.lastSeenAt,
    this.distanceKm,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;
  final bool isOnline;
  final DateTime? lastSeenAt;
  final double? distanceKm;

  factory Station.fromJson(Map<String, dynamic> json) {
    return Station(
      id: json['id'] as String? ?? json['station_id'] as String? ?? '',
      name: json['name'] as String? ?? json['station_name'] as String? ?? '',
      lat: (json['lat'] as num?)?.toDouble() ?? 0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0,
      isOnline: json['is_online'] as bool? ?? true,
      lastSeenAt: DateTime.tryParse(json['last_seen_at'] as String? ?? ''),
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': lat,
    'lng': lng,
    'is_online': isOnline,
    'last_seen_at': lastSeenAt?.toIso8601String(),
    'distance_km': distanceKm,
  };

  Station copyWith({
    String? id,
    String? name,
    double? lat,
    double? lng,
    bool? isOnline,
    DateTime? lastSeenAt,
    double? distanceKm,
  }) {
    return Station(
      id: id ?? this.id,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      isOnline: isOnline ?? this.isOnline,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      distanceKm: distanceKm ?? this.distanceKm,
    );
  }
}
