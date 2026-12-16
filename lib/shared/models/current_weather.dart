import 'enums.dart';

class CurrentWeather {
  const CurrentWeather({
    required this.stationId,
    required this.stationName,
    required this.isOnline,
    required this.updatedAt,
    required this.temperatureC,
    required this.feelsLikeC,
    required this.humidityPct,
    required this.pressureHpa,
    required this.windSpeedMs,
    required this.lightLux,
    required this.rainDetected,
    required this.rainIntensityPct,
    required this.condition,
    required this.conditionLabel,
    required this.todayMinC,
    required this.todayMaxC,
    this.windDirectionDeg,
    this.source = 'local_model',
  });

  final String stationId;
  final String stationName;
  final bool isOnline;
  final DateTime updatedAt;
  final double temperatureC;
  final double feelsLikeC;
  final double humidityPct;
  final double pressureHpa;
  final double windSpeedMs;
  final double? windDirectionDeg;
  final double lightLux;
  final bool rainDetected;
  final double rainIntensityPct;
  final WeatherCondition condition;
  final String conditionLabel;
  final double todayMinC;
  final double todayMaxC;
  final String source;

  factory CurrentWeather.fromJson(Map<String, dynamic> json) {
    final parsedUpdatedAt = DateTime.tryParse(
      json['updated_at'] as String? ?? '',
    );
    final updatedAt = (parsedUpdatedAt ?? DateTime.now()).toLocal();
    final condition = WeatherCondition.fromApi(json['condition'] as String?);
    final rainDetected = json['rain_detected'] as bool? ?? false;
    final temperatureC = (json['temperature_c'] as num?)?.toDouble() ?? 0;
    final lightLux = (json['light_lux'] as num?)?.toDouble() ?? 0;
    final isNight = updatedAt.hour < 6 || updatedAt.hour >= 18;
    final resolved = json['condition'] == null
        ? WeatherCondition.fallback(
            rainDetected: rainDetected,
            temperatureC: temperatureC,
            lightLux: lightLux,
            isNight: isNight,
          )
        : condition;
    return CurrentWeather(
      stationId: json['station_id'] as String? ?? '',
      stationName: json['station_name'] as String? ?? 'Stasiun',
      isOnline: json['is_online'] as bool? ?? true,
      updatedAt: updatedAt,
      temperatureC: temperatureC,
      feelsLikeC: (json['feels_like_c'] as num?)?.toDouble() ?? temperatureC,
      humidityPct: (json['humidity_pct'] as num?)?.toDouble() ?? 0,
      pressureHpa: (json['pressure_hpa'] as num?)?.toDouble() ?? 0,
      windSpeedMs: (json['wind_speed_ms'] as num?)?.toDouble() ?? 0,
      windDirectionDeg: (json['wind_direction_deg'] as num?)?.toDouble(),
      lightLux: lightLux,
      rainDetected: rainDetected,
      rainIntensityPct: (json['rain_intensity_pct'] as num?)?.toDouble() ?? 0,
      condition: resolved,
      conditionLabel: json['condition_label'] as String? ?? resolved.label,
      todayMinC: (json['today_min_c'] as num?)?.toDouble() ?? temperatureC,
      todayMaxC: (json['today_max_c'] as num?)?.toDouble() ?? temperatureC,
      source: json['source'] as String? ?? 'local_model',
    );
  }

  Map<String, dynamic> toJson() => {
    'station_id': stationId,
    'station_name': stationName,
    'is_online': isOnline,
    'updated_at': updatedAt.toIso8601String(),
    'temperature_c': temperatureC,
    'feels_like_c': feelsLikeC,
    'humidity_pct': humidityPct,
    'pressure_hpa': pressureHpa,
    'wind_speed_ms': windSpeedMs,
    'wind_direction_deg': windDirectionDeg,
    'light_lux': lightLux,
    'rain_detected': rainDetected,
    'rain_intensity_pct': rainIntensityPct,
    'condition': condition.apiValue,
    'condition_label': conditionLabel,
    'today_min_c': todayMinC,
    'today_max_c': todayMaxC,
    'source': source,
  };

  CurrentWeather copyWith({
    String? stationId,
    String? stationName,
    bool? isOnline,
    DateTime? updatedAt,
    double? temperatureC,
    double? feelsLikeC,
    double? humidityPct,
    double? pressureHpa,
    double? windSpeedMs,
    double? windDirectionDeg,
    double? lightLux,
    bool? rainDetected,
    double? rainIntensityPct,
    WeatherCondition? condition,
    String? conditionLabel,
    double? todayMinC,
    double? todayMaxC,
    String? source,
  }) {
    return CurrentWeather(
      stationId: stationId ?? this.stationId,
      stationName: stationName ?? this.stationName,
      isOnline: isOnline ?? this.isOnline,
      updatedAt: updatedAt ?? this.updatedAt,
      temperatureC: temperatureC ?? this.temperatureC,
      feelsLikeC: feelsLikeC ?? this.feelsLikeC,
      humidityPct: humidityPct ?? this.humidityPct,
      pressureHpa: pressureHpa ?? this.pressureHpa,
      windSpeedMs: windSpeedMs ?? this.windSpeedMs,
      windDirectionDeg: windDirectionDeg ?? this.windDirectionDeg,
      lightLux: lightLux ?? this.lightLux,
      rainDetected: rainDetected ?? this.rainDetected,
      rainIntensityPct: rainIntensityPct ?? this.rainIntensityPct,
      condition: condition ?? this.condition,
      conditionLabel: conditionLabel ?? this.conditionLabel,
      todayMinC: todayMinC ?? this.todayMinC,
      todayMaxC: todayMaxC ?? this.todayMaxC,
      source: source ?? this.source,
    );
  }
}
