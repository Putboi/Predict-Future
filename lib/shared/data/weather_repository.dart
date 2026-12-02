import '../../features/alerts/domain/weather_alert.dart';
import '../models/current_weather.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';
import '../models/sensor_point.dart';
import '../models/station.dart';

abstract class WeatherRepository {
  Future<List<Station>> getStations({String? query, double? lat, double? lng});

  Future<Station> getStation(String id);

  Future<CurrentWeather> getCurrent(String stationId);

  Future<HourlyForecastBundle> getHourlyForecast(
    String stationId, {
    int hours = 48,
  });

  Future<DailyForecastBundle> getDailyForecast(
    String stationId, {
    int days = 7,
  });

  Future<List<SensorPoint>> getHistory(
    String stationId, {
    required SensorParameter param,
    required HistoryRange range,
  });

  Future<List<WeatherAlert>> getAlerts(String stationId);

  Future<void> retrainModel();
}
