import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../../app/constants.dart';
import '../../core/error/app_exception.dart';
import '../../core/utils/geo.dart';
import '../../features/alerts/domain/weather_alert.dart';
import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';
import '../models/sensor_point.dart';
import '../models/station.dart';
import 'weather_repository.dart';

class MockWeatherRepository implements WeatherRepository {
  MockWeatherRepository({
    required SharedPreferences prefs,
    this.scenario = MockScenario.normal,
  }) : _prefs = prefs;

  final SharedPreferences _prefs;
  final MockScenario scenario;
  String _modelVersion = 'rf-2026-12-01';

  static const List<Station> _stations = [
    Station(
      id: 'STN-001',
      name: 'Stasiun Kampus',
      lat: -6.9932,
      lng: 110.4203,
      isOnline: true,
    ),
    Station(
      id: 'STN-002',
      name: 'Stasiun Tembalang',
      lat: -7.0510,
      lng: 110.4381,
      isOnline: true,
    ),
    Station(
      id: 'STN-003',
      name: 'Stasiun Simpang Lima',
      lat: -6.9920,
      lng: 110.4220,
      isOnline: true,
    ),
    Station(
      id: 'STN-004',
      name: 'Stasiun Bandungan',
      lat: -7.2110,
      lng: 110.4010,
      isOnline: false,
    ),
    Station(
      id: 'STN-005',
      name: 'Stasiun UNDIP Pleburan',
      lat: -7.0050,
      lng: 110.4380,
      isOnline: true,
    ),
  ];

  static const Map<String, double> _tempOffset = {
    'STN-001': 0,
    'STN-002': 0.6,
    'STN-003': 1.1,
    'STN-004': -3.2,
    'STN-005': 0.3,
  };

  Station _findStation(String id) {
    return _stations.firstWhere(
      (s) => s.id == id,
      orElse: () => throw AppException.notFound('Stasiun tidak ditemukan.'),
    );
  }

  Future<void> _simulateLatency() async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (scenario == MockScenario.error) {
      throw AppException.network();
    }
  }

  bool _isOnline(String stationId) {
    if (scenario == MockScenario.offline && stationId == 'STN-001') {
      return false;
    }
    return _findStation(stationId).isOnline;
  }

  @override
  Future<List<Station>> getStations({
    String? query,
    double? lat,
    double? lng,
  }) async {
    await _simulateLatency();
    final originLat = lat ?? AppConstants.defaultLat;
    final originLng = lng ?? AppConstants.defaultLng;
    final normalizedQuery = query?.trim().toLowerCase() ?? '';
    final result =
        _stations
            .where(
              (s) =>
                  normalizedQuery.isEmpty ||
                  s.name.toLowerCase().contains(normalizedQuery),
            )
            .map(
              (s) => s.copyWith(
                isOnline: _isOnline(s.id),
                lastSeenAt: _isOnline(s.id)
                    ? DateTime.now()
                    : DateTime.now().subtract(const Duration(hours: 2)),
                distanceKm: distanceInKm(originLat, originLng, s.lat, s.lng),
              ),
            )
            .toList()
          ..sort((a, b) => (a.distanceKm ?? 0).compareTo(b.distanceKm ?? 0));
    return result;
  }

  @override
  Future<Station> getStation(String id) async {
    await _simulateLatency();
    final station = _findStation(id);
    final online = _isOnline(id);
    return station.copyWith(
      isOnline: online,
      lastSeenAt: online
          ? DateTime.now()
          : DateTime.now().subtract(const Duration(hours: 2)),
      distanceKm: distanceInKm(
        AppConstants.defaultLat,
        AppConstants.defaultLng,
        station.lat,
        station.lng,
      ),
    );
  }

  @override
  Future<CurrentWeather> getCurrent(String stationId) async {
    await _simulateLatency();
    final station = _findStation(stationId);
    final now = DateTime.now();
    final online = _isOnline(stationId);
    final weather = _buildCurrent(station, now, online: online);
    if (online) {
      await _prefs.setString(
        'cache_current_$stationId',
        jsonEncode(weather.toJson()),
      );
    }
    return weather;
  }

  CurrentWeather _buildCurrent(
    Station station,
    DateTime now, {
    required bool online,
  }) {
    final offset = _tempOffset[station.id] ?? 0;
    final hour = now.hour + now.minute / 60;
    final diurnal = math.sin((hour - 6) / 24 * 2 * math.pi);
    final random = math.Random(station.id.hashCode + now.minute);
    final temperature =
        (28.5 + offset + 4.7 * diurnal + random.nextDouble() * 0.8)
            .clamp(18.0, 38.0)
            .toDouble();
    final humidity = (73 - 16 * diurnal + random.nextDouble() * 5)
        .clamp(40.0, 96.0)
        .toDouble();
    final pressure =
        1009 +
        1.3 * math.sin((hour - 3) / 24 * 2 * math.pi) +
        random.nextDouble() * 0.7;
    final wind =
        (1.6 +
                3.2 * math.sin(((hour - 9) / 24) * 2 * math.pi).abs() +
                random.nextDouble() * 1.2)
            .clamp(0.0, 12.0)
            .toDouble();
    final night = hour < 6 || hour >= 18;
    final daylight = night
        ? 0.0
        : (math.sin(((hour - 6) / 12) * math.pi)).clamp(0.0, 1.0).toDouble();
    final light = daylight * 62000 + (night ? 0 : random.nextDouble() * 4000);
    final rain = humidity > 82 && random.nextDouble() > 0.72;
    final intensity = rain ? 20 + random.nextDouble() * 65 : 0.0;
    final condition = _conditionFor(
      rain: rain,
      intensity: intensity,
      temperature: temperature,
      light: light,
      night: night,
      humidity: humidity,
    );
    final feelsLike = temperature >= 27
        ? _heatIndex(temperature, humidity)
        : temperature - 0.8;

    return CurrentWeather(
      stationId: station.id,
      stationName: station.name,
      isOnline: online,
      updatedAt: online ? now : now.subtract(const Duration(minutes: 24)),
      temperatureC: _round1(temperature),
      feelsLikeC: _round1(feelsLike),
      humidityPct: _round1(humidity),
      pressureHpa: _round1(pressure),
      windSpeedMs: _round1(wind),
      lightLux: _round1(light),
      rainDetected: rain,
      rainIntensityPct: _round1(intensity),
      condition: condition,
      conditionLabel: condition.label,
      todayMinC: _round1(24.5 + offset),
      todayMaxC: _round1(33.5 + offset),
      source: 'local_model',
    );
  }

  WeatherCondition _conditionFor({
    required bool rain,
    required double intensity,
    required double temperature,
    required double light,
    required bool night,
    required double humidity,
  }) {
    if (rain) {
      if (intensity > 70) return WeatherCondition.thunderstorm;
      if (intensity > 45) return WeatherCondition.heavyRain;
      return WeatherCondition.rain;
    }
    if (night) {
      return humidity > 78
          ? WeatherCondition.nightCloudy
          : WeatherCondition.nightClear;
    }
    if (light > 45000) {
      return humidity > 70
          ? WeatherCondition.partlyCloudy
          : WeatherCondition.sunny;
    }
    return WeatherCondition.cloudy;
  }

  @override
  Future<HourlyForecastBundle> getHourlyForecast(
    String stationId, {
    int hours = 48,
  }) async {
    await _simulateLatency();
    _findStation(stationId);
    final offset = _tempOffset[stationId] ?? 0;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day, now.hour);
    final result = <HourlyForecast>[];
    for (var i = 0; i < hours; i++) {
      final time = start.add(Duration(hours: i));
      final hour = time.hour + time.minute / 60;
      final diurnal = math.sin((hour - 6) / 24 * 2 * math.pi);
      final random = math.Random(stationId.hashCode + i * 17);
      final temp = (28.5 + offset + 4.7 * diurnal + random.nextDouble() * 1.2)
          .clamp(18.0, 38.0)
          .toDouble();
      final humidity = (73 - 16 * diurnal + random.nextDouble() * 6)
          .clamp(40.0, 96.0)
          .toDouble();
      final rainProbability = ((humidity - 58) * 2.2 + random.nextDouble() * 15)
          .clamp(0.0, 100.0)
          .toDouble();
      final night = hour < 6 || hour >= 18;
      final light = night
          ? 0.0
          : (math.sin(((hour - 6) / 12) * math.pi)).clamp(0.0, 1.0).toDouble() *
                62000;
      final condition = _conditionFor(
        rain: rainProbability > 72 && random.nextDouble() > 0.5,
        intensity: rainProbability > 80 ? 60 : 35,
        temperature: temp,
        light: light,
        night: night,
        humidity: humidity,
      );
      result.add(
        HourlyForecast(
          time: time,
          temperatureC: _round1(temp),
          rainProbabilityPct: _round1(rainProbability),
          windSpeedMs: _round1(1.5 + random.nextDouble() * 3.5),
          humidityPct: _round1(humidity),
          condition: condition,
        ),
      );
    }
    return HourlyForecastBundle(
      stationId: stationId,
      generatedAt: now,
      modelVersion: _modelVersion,
      source: 'local_model',
      hours: result,
    );
  }

  @override
  Future<DailyForecastBundle> getDailyForecast(
    String stationId, {
    int days = 7,
  }) async {
    await _simulateLatency();
    _findStation(stationId);
    final offset = _tempOffset[stationId] ?? 0;
    final today = DateTime.now();
    final result = <DailyForecast>[];
    for (var i = 1; i <= days; i++) {
      final date = DateTime(today.year, today.month, today.day + i);
      final random = math.Random(stationId.hashCode + i * 53);
      final rainProbability = 15 + random.nextDouble() * 75;
      final condition = _dailyCondition(rainProbability);
      final min = (24.2 + offset + (random.nextDouble() - 0.5) * 2.2)
          .clamp(16.0, 30.0)
          .toDouble();
      final max = (33.2 + offset + (random.nextDouble() - 0.5) * 3.0)
          .clamp(22.0, 39.0)
          .toDouble();
      result.add(
        DailyForecast(
          date: date,
          tempMinC: _round1(min),
          tempMaxC: _round1(max),
          tempAvgC: _round1((min + max) / 2),
          humidityPct: _round0(62 + random.nextDouble() * 28),
          pressureHpa: _round1(1007 + random.nextDouble() * 5),
          windSpeedMs: _round1(1.4 + random.nextDouble() * 3.8),
          rainProbabilityPct: _round0(rainProbability),
          condition: condition,
        ),
      );
    }
    return DailyForecastBundle(
      stationId: stationId,
      generatedAt: DateTime.now(),
      modelVersion: _modelVersion,
      source: 'local_model',
      days: result,
    );
  }

  WeatherCondition _dailyCondition(double rainProbability) {
    if (rainProbability > 72) return WeatherCondition.heavyRain;
    if (rainProbability > 52) return WeatherCondition.rain;
    if (rainProbability > 35) return WeatherCondition.cloudy;
    if (rainProbability > 22) return WeatherCondition.partlyCloudy;
    return WeatherCondition.sunny;
  }

  @override
  Future<List<SensorPoint>> getHistory(
    String stationId, {
    required SensorParameter param,
    required HistoryRange range,
  }) async {
    await _simulateLatency();
    final station = _findStation(stationId);
    final offset = _tempOffset[stationId] ?? 0;
    final now = DateTime.now();
    final start = now.subtract(range.duration);
    final totalSteps = range.duration.inSeconds ~/ range.step.inSeconds;
    final points = <SensorPoint>[];
    for (var i = 0; i <= totalSteps; i++) {
      final time = start.add(Duration(seconds: range.step.inSeconds * i));
      final hour = time.hour + time.minute / 60;
      final diurnal = math.sin((hour - 6) / 24 * 2 * math.pi);
      final random = math.Random(station.id.hashCode + i * 31);
      final noise = (random.nextDouble() - 0.5) * 1.6;
      final night = hour < 6 || hour >= 18;
      final daylight = night
          ? 0.0
          : (math.sin(((hour - 6) / 12) * math.pi)).clamp(0.0, 1.0).toDouble();
      final value = switch (param) {
        SensorParameter.temperature => 28.5 + offset + 4.7 * diurnal + noise,
        SensorParameter.humidity =>
          73 - 16 * diurnal + (random.nextDouble() - 0.5) * 4,
        SensorParameter.wind =>
          1.6 +
              3.2 * math.sin(((hour - 9) / 24) * 2 * math.pi).abs() +
              (random.nextDouble() - 0.5) * 1.4,
        SensorParameter.pressure =>
          1009 + 1.3 * math.sin((hour - 3) / 24 * 2 * math.pi) + noise * 0.4,
        SensorParameter.light =>
          (daylight * 62000 + random.nextDouble() * 2500)
              .clamp(0.0, 70000.0)
              .toDouble(),
        SensorParameter.rain =>
          random.nextDouble() > 0.86 ? 20 + random.nextDouble() * 60 : 0.0,
      };
      points.add(SensorPoint(time: time, value: _round1(value)));
    }
    return points;
  }

  @override
  Future<List<WeatherAlert>> getAlerts(String stationId) async {
    await _simulateLatency();
    return const [];
  }

  @override
  Future<void> retrainModel() async {
    await _simulateLatency();
    await Future<void>.delayed(const Duration(seconds: 2));
    final now = DateTime.now();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    _modelVersion = 'rf-${now.year}-$month-$day';
  }

  static double _heatIndex(double t, double rh) {
    return -8.78469475556 +
        1.61139411 * t +
        2.33854883889 * rh -
        0.14611605 * t * rh -
        0.012308094 * t * t -
        0.0164248277778 * rh * rh +
        0.002211732 * t * t * rh +
        0.00072546 * t * rh * rh -
        0.000003582 * t * t * rh * rh;
  }

  static double _round1(double value) => (value * 10).roundToDouble() / 10;

  static double _round0(double value) => value.roundToDouble();
}
