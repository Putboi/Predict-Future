import 'enums.dart';

class HourlyForecast {
  const HourlyForecast({
    required this.time,
    required this.temperatureC,
    required this.rainProbabilityPct,
    required this.windSpeedMs,
    required this.humidityPct,
    required this.condition,
  });

  final DateTime time;
  final double temperatureC;
  final double rainProbabilityPct;
  final double windSpeedMs;
  final double humidityPct;
  final WeatherCondition condition;

  factory HourlyForecast.fromJson(Map<String, dynamic> json) {
    return HourlyForecast(
      time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
      temperatureC: (json['temperature_c'] as num?)?.toDouble() ?? 0,
      rainProbabilityPct:
          (json['rain_probability_pct'] as num?)?.toDouble() ?? 0,
      windSpeedMs: (json['wind_speed_ms'] as num?)?.toDouble() ?? 0,
      humidityPct: (json['humidity_pct'] as num?)?.toDouble() ?? 0,
      condition: WeatherCondition.fromApi(json['condition'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {
    'time': time.toIso8601String(),
    'temperature_c': temperatureC,
    'rain_probability_pct': rainProbabilityPct,
    'wind_speed_ms': windSpeedMs,
    'humidity_pct': humidityPct,
    'condition': condition.apiValue,
  };
}

class HourlyForecastBundle {
  const HourlyForecastBundle({
    required this.stationId,
    required this.generatedAt,
    required this.modelVersion,
    required this.source,
    required this.hours,
  });

  final String stationId;
  final DateTime generatedAt;
  final String modelVersion;
  final String source;
  final List<HourlyForecast> hours;

  factory HourlyForecastBundle.fromJson(Map<String, dynamic> json) {
    final list = (json['hours'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(HourlyForecast.fromJson)
        .toList();
    return HourlyForecastBundle(
      stationId: json['station_id'] as String? ?? '',
      generatedAt:
          DateTime.tryParse(json['generated_at'] as String? ?? '') ??
          DateTime.now(),
      modelVersion: json['model_version'] as String? ?? '-',
      source: json['source'] as String? ?? 'local_model',
      hours: list,
    );
  }

  Map<String, dynamic> toJson() => {
    'station_id': stationId,
    'generated_at': generatedAt.toIso8601String(),
    'model_version': modelVersion,
    'source': source,
    'hours': hours.map((e) => e.toJson()).toList(),
  };
}

class DailyForecast {
  const DailyForecast({
    required this.date,
    required this.tempMinC,
    required this.tempMaxC,
    required this.tempAvgC,
    required this.humidityPct,
    required this.pressureHpa,
    required this.windSpeedMs,
    required this.rainProbabilityPct,
    required this.condition,
  });

  final DateTime date;
  final double tempMinC;
  final double tempMaxC;
  final double tempAvgC;
  final double humidityPct;
  final double pressureHpa;
  final double windSpeedMs;
  final double rainProbabilityPct;
  final WeatherCondition condition;

  factory DailyForecast.fromJson(Map<String, dynamic> json) {
    return DailyForecast(
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      tempMinC: (json['temp_min_c'] as num?)?.toDouble() ?? 0,
      tempMaxC: (json['temp_max_c'] as num?)?.toDouble() ?? 0,
      tempAvgC: (json['temp_avg_c'] as num?)?.toDouble() ?? 0,
      humidityPct: (json['humidity_pct'] as num?)?.toDouble() ?? 0,
      pressureHpa: (json['pressure_hpa'] as num?)?.toDouble() ?? 0,
      windSpeedMs: (json['wind_speed_ms'] as num?)?.toDouble() ?? 0,
      rainProbabilityPct:
          (json['rain_probability_pct'] as num?)?.toDouble() ?? 0,
      condition: WeatherCondition.fromApi(json['condition'] as String?),
    );
  }

  Map<String, dynamic> toJson() => {
    'date': date.toIso8601String(),
    'temp_min_c': tempMinC,
    'temp_max_c': tempMaxC,
    'temp_avg_c': tempAvgC,
    'humidity_pct': humidityPct,
    'pressure_hpa': pressureHpa,
    'wind_speed_ms': windSpeedMs,
    'rain_probability_pct': rainProbabilityPct,
    'condition': condition.apiValue,
  };
}

class DailyForecastBundle {
  const DailyForecastBundle({
    required this.stationId,
    required this.generatedAt,
    required this.modelVersion,
    required this.source,
    required this.days,
  });

  final String stationId;
  final DateTime generatedAt;
  final String modelVersion;
  final String source;
  final List<DailyForecast> days;

  factory DailyForecastBundle.fromJson(Map<String, dynamic> json) {
    final list = (json['days'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(DailyForecast.fromJson)
        .toList();
    return DailyForecastBundle(
      stationId: json['station_id'] as String? ?? '',
      generatedAt:
          DateTime.tryParse(json['generated_at'] as String? ?? '') ??
          DateTime.now(),
      modelVersion: json['model_version'] as String? ?? '-',
      source: json['source'] as String? ?? 'local_model',
      days: list,
    );
  }

  Map<String, dynamic> toJson() => {
    'station_id': stationId,
    'generated_at': generatedAt.toIso8601String(),
    'model_version': modelVersion,
    'source': source,
    'days': days.map((e) => e.toJson()).toList(),
  };
}
