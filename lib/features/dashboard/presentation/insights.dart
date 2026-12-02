import '../../../shared/models/current_weather.dart';
import '../../../shared/models/forecasts.dart';

String buildWeatherInsight({
  required CurrentWeather weather,
  required List<HourlyForecast> hours,
  required List<DailyForecast> days,
}) {
  final messages = <String>[];
  final nextSixHours = hours.take(6).toList();

  if (!weather.isOnline) {
    messages.add(
      'Stasiun sedang offline, data yang tampil adalah data terakhir.',
    );
  }

  final rainSoon = nextSixHours.any((h) => h.rainProbabilityPct >= 60);
  if (weather.rainDetected) {
    messages.add(
      'Hujan sedang terdeteksi di lokasi stasiun. Bawa payung bila hendak keluar.',
    );
  } else if (rainSoon) {
    final firstRain = nextSixHours.firstWhere(
      (h) => h.rainProbabilityPct >= 60,
    );
    messages.add(
      'Kemungkinan hujan sekitar pukul ${firstRain.time.hour.toString().padLeft(2, '0')}.00. Siapkan payung.',
    );
  }

  if (weather.temperatureC >= 33 || weather.feelsLikeC >= 36) {
    messages.add(
      'Indeks panas tinggi. Hindari aktivitas berat di luar ruangan pada siang hari.',
    );
  } else if (weather.temperatureC <= 22) {
    messages.add('Suhu cukup sejuk, nyaman untuk aktivitas luar ruangan.');
  }

  if (weather.windSpeedMs >= 8) {
    messages.add(
      'Angin cukup kencang. Hati-hati untuk pengendara sepeda motor.',
    );
  }
  if (weather.humidityPct >= 85) {
    messages.add(
      'Udara sangat lembap, pengeringan pakaian mungkin lebih lama.',
    );
  }
  if (weather.pressureHpa <= 1005) {
    messages.add(
      'Tekanan udara rendah, potensi cuaca berubah dalam beberapa jam ke depan.',
    );
  }

  if (messages.isEmpty) {
    final tomorrow = days.isNotEmpty ? days.first : null;
    if (tomorrow != null && tomorrow.rainProbabilityPct >= 55) {
      messages.add(
        'Cuaca hari ini relatif stabil. Besok berpotensi hujan, tetap siapkan payung.',
      );
    } else {
      messages.add('Cuaca relatif stabil. Waktu yang baik untuk beraktivitas.');
    }
  }

  return messages.take(2).join(' ');
}
