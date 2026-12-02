import 'package:dio/dio.dart';

import '../../core/error/app_exception.dart';
import '../../features/alerts/domain/weather_alert.dart';
import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';
import '../models/sensor_point.dart';
import '../models/station.dart';
import 'weather_repository.dart';

class RemoteWeatherRepository implements WeatherRepository {
  RemoteWeatherRepository(this._dio);

  final Dio _dio;

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw _mapDioError(error);
    } on AppException {
      rethrow;
    } catch (_) {
      throw AppException.invalidResponse();
    }
  }

  AppException _mapDioError(DioException error) {
    if (error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout) {
      return AppException.timeout();
    }
    if (error.type == DioExceptionType.connectionError) {
      return AppException.network();
    }
    final status = error.response?.statusCode;
    final data = error.response?.data;
    String? serverMessage;
    if (data is Map<String, dynamic>) {
      final inner = data['error'];
      if (inner is Map<String, dynamic>) {
        serverMessage = inner['message'] as String?;
      }
    }
    if (status == 401) return AppException.unauthorized();
    if (status != null && status >= 500) {
      return AppException.server(serverMessage);
    }
    if (status == 404) {
      return AppException.notFound(serverMessage ?? 'Data tidak ditemukan.');
    }
    if (serverMessage != null) {
      return AppException('HTTP_$status', serverMessage);
    }
    return AppException.network();
  }

  @override
  Future<List<Station>> getStations({
    String? query,
    double? lat,
    double? lng,
  }) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>(
        '/stations',
        queryParameters: {
          if (query != null && query.isNotEmpty) 'query': query,
          if (lat != null) 'lat': lat,
          if (lng != null) 'lng': lng,
        },
      );
      final data = response.data;
      final list = data is List
          ? data
          : (data is Map<String, dynamic> ? data['stations'] as List? : null);
      if (list == null) throw AppException.invalidResponse();
      return list
          .whereType<Map<String, dynamic>>()
          .map(Station.fromJson)
          .toList();
    });
  }

  @override
  Future<Station> getStation(String id) async {
    return _guard(() async {
      final response = await _dio.get<Map<String, dynamic>>('/stations/$id');
      return Station.fromJson(response.data ?? const {});
    });
  }

  @override
  Future<CurrentWeather> getCurrent(String stationId) async {
    return _guard(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/stations/$stationId/current',
      );
      return CurrentWeather.fromJson(response.data ?? const {});
    });
  }

  @override
  Future<HourlyForecastBundle> getHourlyForecast(
    String stationId, {
    int hours = 48,
  }) async {
    return _guard(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/stations/$stationId/forecast/hourly',
        queryParameters: {'hours': hours},
      );
      return HourlyForecastBundle.fromJson(response.data ?? const {});
    });
  }

  @override
  Future<DailyForecastBundle> getDailyForecast(
    String stationId, {
    int days = 7,
  }) async {
    return _guard(() async {
      final response = await _dio.get<Map<String, dynamic>>(
        '/stations/$stationId/forecast/daily',
        queryParameters: {'days': days},
      );
      return DailyForecastBundle.fromJson(response.data ?? const {});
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
        '/stations/$stationId/history',
        queryParameters: {'param': param.apiParam, 'range': range.apiValue},
      );
      final data = response.data;
      final list = data is List
          ? data
          : (data is Map<String, dynamic> ? data['points'] as List? : null);
      if (list == null) throw AppException.invalidResponse();
      return list
          .whereType<Map<String, dynamic>>()
          .map(SensorPoint.fromJson)
          .toList();
    });
  }

  @override
  Future<List<WeatherAlert>> getAlerts(String stationId) async {
    return _guard(() async {
      final response = await _dio.get<dynamic>('/stations/$stationId/alerts');
      final data = response.data;
      final list = data is List
          ? data
          : (data is Map<String, dynamic> ? data['alerts'] as List? : null);
      if (list == null) return const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(WeatherAlert.fromJson)
          .toList();
    });
  }

  @override
  Future<void> retrainModel() async {
    return _guard(() async {
      await _dio.post<dynamic>('/model/retrain');
    });
  }
}
