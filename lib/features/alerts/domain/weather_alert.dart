enum AlertType {
  highTemperature,
  strongWind,
  rain,
  pressureDrop;

  String get label => switch (this) {
    AlertType.highTemperature => 'Suhu tinggi',
    AlertType.strongWind => 'Angin kencang',
    AlertType.rain => 'Hujan terdeteksi',
    AlertType.pressureDrop => 'Tekanan turun',
  };
}

enum AlertSeverity {
  info,
  warning,
  danger;

  String get label => switch (this) {
    AlertSeverity.info => 'Info',
    AlertSeverity.warning => 'Waspada',
    AlertSeverity.danger => 'Bahaya',
  };
}

class WeatherAlert {
  const WeatherAlert({
    required this.id,
    required this.stationId,
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
    required this.createdAt,
    this.isRead = false,
  });

  final String id;
  final String stationId;
  final AlertType type;
  final AlertSeverity severity;
  final String title;
  final String message;
  final DateTime createdAt;
  final bool isRead;

  factory WeatherAlert.fromJson(Map<String, dynamic> json) {
    return WeatherAlert(
      id: json['id'] as String? ?? '',
      stationId: json['station_id'] as String? ?? '',
      type: AlertType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => AlertType.highTemperature,
      ),
      severity: AlertSeverity.values.firstWhere(
        (e) => e.name == json['severity'],
        orElse: () => AlertSeverity.info,
      ),
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      isRead: json['is_read'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'station_id': stationId,
    'type': type.name,
    'severity': severity.name,
    'title': title,
    'message': message,
    'created_at': createdAt.toIso8601String(),
    'is_read': isRead,
  };

  WeatherAlert copyWith({bool? isRead}) => WeatherAlert(
    id: id,
    stationId: stationId,
    type: type,
    severity: severity,
    title: title,
    message: message,
    createdAt: createdAt,
    isRead: isRead ?? this.isRead,
  );
}
