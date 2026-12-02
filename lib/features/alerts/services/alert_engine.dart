import '../../../shared/models/current_weather.dart';
import '../domain/alert_thresholds.dart';
import '../domain/weather_alert.dart';

class AlertEvaluation {
  const AlertEvaluation({
    required this.type,
    required this.severity,
    required this.title,
    required this.message,
  });

  final AlertType type;
  final AlertSeverity severity;
  final String title;
  final String message;

  WeatherAlert toAlert(String stationId) {
    final now = DateTime.now();
    return WeatherAlert(
      id: '$stationId-${type.name}-${now.millisecondsSinceEpoch}',
      stationId: stationId,
      type: type,
      severity: severity,
      title: title,
      message: message,
      createdAt: now,
    );
  }
}

class AlertEngine {
  const AlertEngine();

  List<AlertEvaluation> evaluate({
    required CurrentWeather weather,
    required AlertThresholds thresholds,
    double? pressureDropHpa,
  }) {
    final result = <AlertEvaluation>[];
    if (weather.temperatureC > thresholds.tempHighC) {
      final excess = weather.temperatureC - thresholds.tempHighC;
      result.add(
        AlertEvaluation(
          type: AlertType.highTemperature,
          severity: excess > 3 ? AlertSeverity.danger : AlertSeverity.warning,
          title: 'Suhu tinggi terdeteksi',
          message:
              'Suhu mencapai ${weather.temperatureC.toStringAsFixed(1)}°C, '
              'melewati ambang ${thresholds.tempHighC.toStringAsFixed(0)}°C. '
              'Hindari aktivitas berat di luar ruangan.',
        ),
      );
    }
    if (weather.windSpeedMs > thresholds.windHighMs) {
      final excess = weather.windSpeedMs - thresholds.windHighMs;
      result.add(
        AlertEvaluation(
          type: AlertType.strongWind,
          severity: excess > 4 ? AlertSeverity.danger : AlertSeverity.warning,
          title: 'Angin kencang terdeteksi',
          message:
              'Kecepatan angin ${weather.windSpeedMs.toStringAsFixed(1)} m/s, '
              'melewati ambang ${thresholds.windHighMs.toStringAsFixed(0)} m/s.',
        ),
      );
    }
    if (thresholds.rainAlertEnabled && weather.rainDetected) {
      result.add(
        AlertEvaluation(
          type: AlertType.rain,
          severity: weather.rainIntensityPct > 55
              ? AlertSeverity.warning
              : AlertSeverity.info,
          title: 'Hujan terdeteksi',
          message:
              'Sensor mendeteksi hujan dengan intensitas '
              '${weather.rainIntensityPct.toStringAsFixed(0)}%. '
              'Bawa payung bila beraktivitas di luar.',
        ),
      );
    }
    if (pressureDropHpa != null &&
        pressureDropHpa > thresholds.pressureDropHpa) {
      result.add(
        AlertEvaluation(
          type: AlertType.pressureDrop,
          severity: pressureDropHpa > 5
              ? AlertSeverity.danger
              : AlertSeverity.warning,
          title: 'Tekanan udara menurun',
          message:
              'Tekanan turun ${pressureDropHpa.toStringAsFixed(1)} hPa dalam '
              '3 jam terakhir. Potensi cuaca memburuk.',
        ),
      );
    }
    return result;
  }
}
