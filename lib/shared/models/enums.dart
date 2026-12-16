enum WeatherCondition {
  sunny,
  partlyCloudy,
  cloudy,
  rain,
  heavyRain,
  thunderstorm,
  nightClear,
  nightCloudy;

  static WeatherCondition fromApi(String? value) {
    return switch (value) {
      'sunny' => WeatherCondition.sunny,
      'partly_cloudy' => WeatherCondition.partlyCloudy,
      'cloudy' => WeatherCondition.cloudy,
      'rain' => WeatherCondition.rain,
      'heavy_rain' => WeatherCondition.heavyRain,
      'thunderstorm' => WeatherCondition.thunderstorm,
      'night_clear' => WeatherCondition.nightClear,
      'night_cloudy' => WeatherCondition.nightCloudy,
      _ => WeatherCondition.cloudy,
    };
  }

  static WeatherCondition fallback({
    required bool rainDetected,
    required double temperatureC,
    required double lightLux,
    required bool isNight,
  }) {
    if (rainDetected) return WeatherCondition.rain;
    // Jika sensor LDR membaca cahaya matahari terang (>= 15.000 lux),
    // hindari klasifikasi malam meskipun jam perangkat/timestamp meleset.
    if (isNight && lightLux < 15000) {
      return lightLux < 50
          ? WeatherCondition.nightClear
          : WeatherCondition.nightCloudy;
    }
    if (lightLux >= 35000 || (temperatureC >= 28 && lightLux >= 12000)) {
      return WeatherCondition.sunny;
    }
    if (lightLux >= 12000) return WeatherCondition.partlyCloudy;
    return WeatherCondition.cloudy;
  }

  String get apiValue => switch (this) {
    WeatherCondition.sunny => 'sunny',
    WeatherCondition.partlyCloudy => 'partly_cloudy',
    WeatherCondition.cloudy => 'cloudy',
    WeatherCondition.rain => 'rain',
    WeatherCondition.heavyRain => 'heavy_rain',
    WeatherCondition.thunderstorm => 'thunderstorm',
    WeatherCondition.nightClear => 'night_clear',
    WeatherCondition.nightCloudy => 'night_cloudy',
  };

  String get label => switch (this) {
    WeatherCondition.sunny => 'Cerah',
    WeatherCondition.partlyCloudy => 'Cerah Berawan',
    WeatherCondition.cloudy => 'Berawan',
    WeatherCondition.rain => 'Hujan',
    WeatherCondition.heavyRain => 'Hujan Lebat',
    WeatherCondition.thunderstorm => 'Badai Petir',
    WeatherCondition.nightClear => 'Malam Cerah',
    WeatherCondition.nightCloudy => 'Malam Berawan',
  };

  bool get isNight =>
      this == WeatherCondition.nightClear ||
      this == WeatherCondition.nightCloudy;
}

enum TemperatureUnit {
  celsius,
  fahrenheit;

  static TemperatureUnit fromName(String? name) => name == 'fahrenheit'
      ? TemperatureUnit.fahrenheit
      : TemperatureUnit.celsius;

  String get symbol => this == TemperatureUnit.celsius ? '°C' : '°F';
  String get label =>
      this == TemperatureUnit.celsius ? 'Celsius (°C)' : 'Fahrenheit (°F)';
}

enum WindUnit {
  metersPerSecond,
  kilometersPerHour,
  knots;

  static WindUnit fromName(String? name) => switch (name) {
    'kilometersPerHour' => WindUnit.kilometersPerHour,
    'knots' => WindUnit.knots,
    _ => WindUnit.metersPerSecond,
  };

  String get symbol => switch (this) {
    WindUnit.metersPerSecond => 'm/s',
    WindUnit.kilometersPerHour => 'km/h',
    WindUnit.knots => 'knot',
  };

  String get label => switch (this) {
    WindUnit.metersPerSecond => 'Meter/detik (m/s)',
    WindUnit.kilometersPerHour => 'Kilometer/jam (km/h)',
    WindUnit.knots => 'Knot',
  };
}

enum PressureUnit {
  hectopascal,
  millimetersOfMercury;

  static PressureUnit fromName(String? name) => name == 'millimetersOfMercury'
      ? PressureUnit.millimetersOfMercury
      : PressureUnit.hectopascal;

  String get symbol => this == PressureUnit.hectopascal ? 'hPa' : 'mmHg';
  String get label => this == PressureUnit.hectopascal
      ? 'Hektopascal (hPa)'
      : 'Milimeter merkuri (mmHg)';
}

enum SensorParameter {
  temperature,
  humidity,
  wind,
  pressure,
  light,
  rain;

  String get label => switch (this) {
    SensorParameter.temperature => 'Suhu',
    SensorParameter.humidity => 'Kelembapan',
    SensorParameter.wind => 'Angin',
    SensorParameter.pressure => 'Tekanan',
    SensorParameter.light => 'Cahaya',
    SensorParameter.rain => 'Hujan',
  };

  String get unit => switch (this) {
    SensorParameter.temperature => '°C',
    SensorParameter.humidity => '%',
    SensorParameter.wind => 'm/s',
    SensorParameter.pressure => 'hPa',
    SensorParameter.light => 'lux',
    SensorParameter.rain => '%',
  };

  String get apiParam => switch (this) {
    SensorParameter.temperature => 'temperature',
    SensorParameter.humidity => 'humidity',
    SensorParameter.wind => 'wind',
    SensorParameter.pressure => 'pressure',
    SensorParameter.light => 'light',
    SensorParameter.rain => 'rain',
  };
}

enum HistoryRange {
  oneHour,
  oneDay,
  sevenDays,
  thirtyDays;

  String get label => switch (this) {
    HistoryRange.oneHour => '1 jam',
    HistoryRange.oneDay => '24 jam',
    HistoryRange.sevenDays => '7 hari',
    HistoryRange.thirtyDays => '30 hari',
  };

  String get apiValue => switch (this) {
    HistoryRange.oneHour => '1h',
    HistoryRange.oneDay => '24h',
    HistoryRange.sevenDays => '7d',
    HistoryRange.thirtyDays => '30d',
  };

  Duration get duration => switch (this) {
    HistoryRange.oneHour => const Duration(hours: 1),
    HistoryRange.oneDay => const Duration(hours: 24),
    HistoryRange.sevenDays => const Duration(days: 7),
    HistoryRange.thirtyDays => const Duration(days: 30),
  };

  Duration get step => switch (this) {
    HistoryRange.oneHour => const Duration(minutes: 5),
    HistoryRange.oneDay => const Duration(hours: 1),
    HistoryRange.sevenDays => const Duration(hours: 6),
    HistoryRange.thirtyDays => const Duration(hours: 12),
  };
}

enum MockScenario {
  normal,
  offline,
  error;

  String get label => switch (this) {
    MockScenario.normal => 'Normal',
    MockScenario.offline => 'Stasiun offline',
    MockScenario.error => 'Error jaringan',
  };
}
