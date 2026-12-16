import 'package:dio/dio.dart';

import '../../app/constants.dart';
import '../../core/error/app_exception.dart';
import '../../core/utils/geo.dart';
import '../../features/alerts/domain/weather_alert.dart';
import '../ml/weather_ml_predictor.dart';
import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';
import '../models/sensor_point.dart';
import '../models/station.dart';
import 'mock_weather_repository.dart';
import 'weather_repository.dart';

/// Repository yang membaca data sensor real-time dan riwayat langsung dari
/// Firebase Realtime Database REST API (tanpa backend API terpisah).
///
/// Struktur node di Firebase RTDB (ditulis oleh ESP32 Gateway Receiver):
/// - `/stations/{stationId}/current.json` -> objek JSON CurrentWeather
/// - `/stations/{stationId}/history.json` -> map push-ID ke objek JSON pembacaan
class FirebaseWeatherRepository implements WeatherRepository {
  FirebaseWeatherRepository({
    required Dio dio,
    required String databaseUrl,
    required MockWeatherRepository fallback,
    required WeatherMlPredictor mlPredictor,
  }) : _dio = dio,
       _databaseUrl = databaseUrl.replaceAll(RegExp(r'/+$'), ''),
       _fallback = fallback,
       _mlPredictor = mlPredictor;

  final Dio _dio;
  final String _databaseUrl;
  final MockWeatherRepository _fallback;
  final WeatherMlPredictor _mlPredictor;

  static const Duration _onlineThreshold = Duration(minutes: 5);

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout ||
          error.type == DioExceptionType.sendTimeout) {
        throw AppException.timeout();
      }
      if (error.type == DioExceptionType.connectionError) {
        throw AppException.network();
      }
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        throw const AppException(
          'FIREBASE_AUTH',
          'Akses Firebase ditolak. Pastikan Rules Realtime Database sudah aktif.',
        );
      }
      if (status == 404) {
        throw AppException.notFound(
          'Database Firebase belum diaktifkan. Aktifkan Realtime Database di Firebase Console.',
        );
      }
      throw AppException.network();
    } on AppException {
      rethrow;
    } catch (_) {
      throw AppException.invalidResponse();
    }
  }

  bool _computeOnline(DateTime updatedAt) {
    final diff = DateTime.now().difference(updatedAt).abs();
    return diff < _onlineThreshold;
  }

  double _extractParam(Map<String, dynamic> row, SensorParameter param) {
    return switch (param) {
      SensorParameter.temperature =>
        (row['temperature_c'] as num?)?.toDouble() ?? 0,
      SensorParameter.humidity =>
        (row['humidity_pct'] as num?)?.toDouble() ?? 0,
      SensorParameter.wind =>
        (row['wind_speed_ms'] as num?)?.toDouble() ?? 0,
      SensorParameter.pressure =>
        (row['pressure_hpa'] as num?)?.toDouble() ?? 0,
      SensorParameter.light =>
        (row['light_lux'] as num?)?.toDouble() ?? 0,
      SensorParameter.rain =>
        (row['rain_intensity_pct'] as num?)?.toDouble() ?? 0,
    };
  }

  @override
  Future<List<Station>> getStations({
    String? query,
    double? lat,
    double? lng,
  }) async {
    return _guard(() async {
      final originLat = lat ?? AppConstants.defaultLat;
      final originLng = lng ?? AppConstants.defaultLng;
      final normalizedQuery = query?.trim().toLowerCase() ?? '';

      final response = await _dio.get<dynamic>('$_databaseUrl/stations.json');
      final raw = response.data;
      final stations = <Station>[];

      if (raw is Map<String, dynamic>) {
        raw.forEach((stationId, value) {
          if (value is Map<String, dynamic>) {
            final current = value['current'];
            final currentMap =
                current is Map<String, dynamic> ? current : const <String, dynamic>{};
            final updatedAt = DateTime.tryParse(
              currentMap['updated_at'] as String? ?? '',
            )?.toLocal();
            final name =
                currentMap['station_name'] as String? ?? 'Stasiun $stationId';
            final isOnline = updatedAt != null && _computeOnline(updatedAt);
            stations.add(
              Station(
                id: stationId,
                name: name,
                lat: AppConstants.defaultLat,
                lng: AppConstants.defaultLng,
                isOnline: isOnline,
                lastSeenAt: updatedAt,
                distanceKm: distanceInKm(
                  originLat,
                  originLng,
                  AppConstants.defaultLat,
                  AppConstants.defaultLng,
                ),
              ),
            );
          }
        });
      }

      if (stations.isEmpty) {
        stations.add(
          Station(
            id: AppConstants.defaultStationId,
            name: 'Stasiun Cuaca ESP32',
            lat: AppConstants.defaultLat,
            lng: AppConstants.defaultLng,
            isOnline: false,
            distanceKm: distanceInKm(
              originLat,
              originLng,
              AppConstants.defaultLat,
              AppConstants.defaultLng,
            ),
          ),
        );
      }

      return stations
          .where(
            (s) =>
                normalizedQuery.isEmpty ||
                s.name.toLowerCase().contains(normalizedQuery) ||
                s.id.toLowerCase().contains(normalizedQuery),
          )
          .toList();
    });
  }

  @override
  Future<Station> getStation(String id) async {
    final stations = await getStations();
    return stations.firstWhere(
      (s) => s.id == id,
      orElse: () => stations.first,
    );
  }

  @override
  Future<CurrentWeather> getCurrent(String stationId) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '$_databaseUrl/stations/$stationId/current.json',
      );
      final data = response.data;
      if (data is! Map<String, dynamic>) {
        throw AppException.notFound(
          'Belum ada data dari ESP32 ($stationId). Nyalakan ESP32 lalu tarik untuk refresh.',
        );
      }

      final parsed = CurrentWeather.fromJson(data);
      final isOnline = _computeOnline(parsed.updatedAt);
      return parsed.copyWith(
        stationId: parsed.stationId.isEmpty ? stationId : parsed.stationId,
        isOnline: isOnline,
        source: 'esp32_firebase',
      );
    });
  }

  @override
  Future<List<SensorPoint>> getHistory(
    String stationId, {
    required SensorParameter param,
    required HistoryRange range,
  }) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '$_databaseUrl/stations/$stationId/history.json',
      );
      final raw = response.data;
      final cutoff = DateTime.now().subtract(range.duration);
      final points = <SensorPoint>[];

      if (raw is Map<String, dynamic>) {
        for (final entry in raw.values) {
          if (entry is! Map<String, dynamic>) continue;
          final ts = DateTime.tryParse(
            entry['updated_at'] as String? ?? '',
          )?.toLocal();
          if (ts == null) continue;
          if (ts.isBefore(cutoff)) continue;
          points.add(SensorPoint(time: ts, value: _extractParam(entry, param)));
        }
      }

      points.sort((a, b) => a.time.compareTo(b.time));

      // Jika history masih kosong, coba ambil 1 titik dari /current agar grafik tetap muncul
      if (points.isEmpty) {
        try {
          final currentResp = await _dio.get<dynamic>(
            '$_databaseUrl/stations/$stationId/current.json',
          );
          final cur = currentResp.data;
          if (cur is Map<String, dynamic>) {
            final ts =
                (DateTime.tryParse(cur['updated_at'] as String? ?? '') ??
                        DateTime.now())
                    .toLocal();
            points.add(SensorPoint(time: ts, value: _extractParam(cur, param)));
          }
        } catch (_) {
          // Abaikan jika current belum tersedia.
        }
      }

      return points;
    });
  }

  /// Hitung perubahan tekanan udara (hPa) dalam [window] terakhir dari history Firebase.
  Future<double> _computePressureDelta(
    String stationId,
    double currentPressure,
    Duration window,
  ) async {
    try {
      final points = await getHistory(
        stationId,
        param: SensorParameter.pressure,
        range: window.inHours <= 3 ? HistoryRange.oneDay : HistoryRange.oneDay,
      );
      if (points.isEmpty) return 0.0;
      final targetTime = DateTime.now().subtract(window);
      var closest = points.first;
      var bestDiff = closest.time.difference(targetTime).abs();
      for (final p in points) {
        final diff = p.time.difference(targetTime).abs();
        if (diff < bestDiff) {
          bestDiff = diff;
          closest = p;
        }
      }
      return (currentPressure - closest.value).clamp(-15.0, 15.0);
    } catch (_) {
      return 0.0;
    }
  }

  /// Prediksi per jam (hingga 48 jam) menggunakan model ML on-device (GBDT)
  /// berbasis data live sensor ESP32 dari Firebase Realtime Database.
  @override
  Future<HourlyForecastBundle> getHourlyForecast(
    String stationId, {
    int hours = 48,
  }) async {
    try {
      final current = await getCurrent(stationId);
      final delta3h = await _computePressureDelta(
        stationId,
        current.pressureHpa,
        const Duration(hours: 3),
      );
      return await _mlPredictor.predictHourly(
        current: current,
        pressureDelta3h: delta3h,
        hours: hours,
      );
    } catch (_) {
      return _fallback.getHourlyForecast(stationId, hours: hours);
    }
  }

  /// Prediksi harian (hingga 7 hari ke depan) menggunakan model ML on-device (GBDT)
  /// berbasis data live sensor ESP32 dari Firebase Realtime Database.
  @override
  Future<DailyForecastBundle> getDailyForecast(
    String stationId, {
    int days = 7,
  }) async {
    try {
      final current = await getCurrent(stationId);
      final delta24h = await _computePressureDelta(
        stationId,
        current.pressureHpa,
        const Duration(hours: 24),
      );
      return await _mlPredictor.predictDaily(
        current: current,
        pressureDelta24h: delta24h,
        days: days,
      );
    } catch (_) {
      return _fallback.getDailyForecast(stationId, days: days);
    }
  }

  /// Hasilkan peringatan cuaca real-time langsung dari sensor ESP32 & prediksi GBDT.
  @override
  Future<List<WeatherAlert>> getAlerts(String stationId) async {
    try {
      final current = await getCurrent(stationId);
      final delta3h = await _computePressureDelta(
        stationId,
        current.pressureHpa,
        const Duration(hours: 3),
      );
      final now = DateTime.now();
      final alerts = <WeatherAlert>[];

      if (current.rainDetected) {
        final heavy = current.rainIntensityPct >= 65;
        alerts.add(
          WeatherAlert(
            id: 'esp32_rain_${now.millisecondsSinceEpoch}',
            stationId: stationId,
            type: AlertType.rain,
            severity: heavy ? AlertSeverity.danger : AlertSeverity.warning,
            title: heavy
                ? 'Hujan lebat terdeteksi di ESP32'
                : 'Hujan terdeteksi di stasiun ESP32',
            message:
                'Sensor hujan membaca intensitas ${current.rainIntensityPct.toStringAsFixed(0)}% '
                'dengan kelembapan ${current.humidityPct.toStringAsFixed(0)}%.',
            createdAt: current.updatedAt,
          ),
        );
      }

      if (delta3h <= -2.0) {
        alerts.add(
          WeatherAlert(
            id: 'esp32_pres_${now.millisecondsSinceEpoch}',
            stationId: stationId,
            type: AlertType.pressureDrop,
            severity: delta3h <= -3.5
                ? AlertSeverity.danger
                : AlertSeverity.warning,
            title: 'Tekanan BMP180 turun cepat',
            message:
                'Tekanan udara turun ${delta3h.abs().toStringAsFixed(1)} hPa '
                'dalam 3 jam terakhir (${current.pressureHpa.toStringAsFixed(1)} hPa). '
                'Waspada potensi hujan atau angin kencang.',
            createdAt: current.updatedAt,
          ),
        );
      }

      if (current.temperatureC >= 35.0) {
        alerts.add(
          WeatherAlert(
            id: 'esp32_temp_${now.millisecondsSinceEpoch}',
            stationId: stationId,
            type: AlertType.highTemperature,
            severity: current.temperatureC >= 38.0
                ? AlertSeverity.danger
                : AlertSeverity.warning,
            title: 'Suhu tinggi terukur (${current.temperatureC.toStringAsFixed(1)}°C)',
            message:
                'Sensor DHT22 mencatat suhu tinggi. Kurangi aktivitas berat di luar ruangan.',
            createdAt: current.updatedAt,
          ),
        );
      }

      if (current.windSpeedMs >= 8.0) {
        alerts.add(
          WeatherAlert(
            id: 'esp32_wind_${now.millisecondsSinceEpoch}',
            stationId: stationId,
            type: AlertType.strongWind,
            severity: current.windSpeedMs >= 12.0
                ? AlertSeverity.danger
                : AlertSeverity.warning,
            title: 'Angin kencang (${current.windSpeedMs.toStringAsFixed(1)} m/s)',
            message:
                'Anemometer mendeteksi hembusan angin kuat di sekitar stasiun.',
            createdAt: current.updatedAt,
          ),
        );
      }

      // Tambahkan peringatan proaktif jika prediksi ML H+1 menunjukkan peluang hujan tinggi
      try {
        final daily = await _mlPredictor.predictDaily(
          current: current,
          pressureDelta24h: delta3h,
          days: 1,
        );
        if (daily.days.isNotEmpty && daily.days.first.rainProbabilityPct >= 65) {
          final tomorrow = daily.days.first;
          alerts.add(
            WeatherAlert(
              id: 'ml_rain_${now.millisecondsSinceEpoch}',
              stationId: stationId,
              type: AlertType.rain,
              severity: AlertSeverity.info,
              title: 'Prediksi ML: Peluang hujan besok ${tomorrow.rainProbabilityPct.toStringAsFixed(0)}%',
              message:
                  'Model GBDT memprediksi kondisi ${tomorrow.condition.label.toLowerCase()} '
                  'dengan suhu ${tomorrow.tempMinC.toStringAsFixed(0)}–${tomorrow.tempMaxC.toStringAsFixed(0)}°C.',
              createdAt: now,
            ),
          );
        }
      } catch (_) {
        // Opsional: abaikan jika model belum termuat.
      }

      return alerts;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<void> retrainModel() {
    return _fallback.retrainModel();
  }
}
