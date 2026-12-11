import '../models/current_weather.dart';

enum StormRiskLevel {
  safe,
  watch,
  warning,
  severe;

  String get label => switch (this) {
    StormRiskLevel.safe => 'Aman & Stabil',
    StormRiskLevel.watch => 'Waspada Awan Hujan',
    StormRiskLevel.warning => 'Siaga Hujan Lokal',
    StormRiskLevel.severe => 'Peringatan Badai Mikro',
  };

  String get etaLabel => switch (this) {
    StormRiskLevel.safe => 'Tidak ada indikasi hujan dekat',
    StormRiskLevel.watch => 'Potensi hujan dalam 30–45 menit',
    StormRiskLevel.warning => 'Hujan lokal diperkirakan 15–30 menit',
    StormRiskLevel.severe => 'Hujan / badai mikro segera tiba (<15 menit)',
  };
}

class SensorFusionSignal {
  const SensorFusionSignal({
    required this.sensorName,
    required this.reading,
    required this.contributionPts,
    required this.maxPts,
    required this.triggered,
    required this.detail,
  });

  final String sensorName;
  final String reading;
  final double contributionPts;
  final double maxPts;
  final bool triggered;
  final String detail;

  double get ratio => maxPts <= 0 ? 0 : (contributionPts / maxPts).clamp(0, 1);
}

class MicroStormAssessment {
  const MicroStormAssessment({
    required this.riskScore,
    required this.level,
    required this.summary,
    required this.etaText,
    required this.pressureDelta3h,
    required this.signals,
    required this.activeTriggerCount,
  });

  final int riskScore;
  final StormRiskLevel level;
  final String summary;
  final String etaText;
  final double pressureDelta3h;
  final List<SensorFusionSignal> signals;
  final int activeTriggerCount;
}

/// Mesin Multi-Sensor Fusion untuk mendeteksi potensi hujan lokal / badai mikro
/// 15–45 menit lebih awal dari fusi 5 sensor fisik ESP32 (BMP180, DHT22, LDR,
/// Anemometer, dan Rain Sensor FC-37).
class MicroStormFusionEngine {
  const MicroStormFusionEngine._();

  static MicroStormAssessment evaluate({
    required CurrentWeather weather,
    double pressureDelta3h = 0.0,
  }) {
    final signals = <SensorFusionSignal>[];
    var totalPts = 0.0;

    // 1. BMP180 Barometric Pressure Drop & Low Pressure (max 32 pts)
    double presPts = 0.0;
    String presDetail = 'Tekanan stabil';
    if (weather.pressureHpa > 800) {
      if (pressureDelta3h <= -3.0) {
        presPts = 32;
        presDetail = 'Turun drastis ${pressureDelta3h.toStringAsFixed(1)} hPa/3j';
      } else if (pressureDelta3h <= -1.5) {
        presPts = 22;
        presDetail = 'Menurun ${pressureDelta3h.toStringAsFixed(1)} hPa/3j';
      } else if (pressureDelta3h <= -0.7) {
        presPts = 11;
        presDetail = 'Sedikit turun ${pressureDelta3h.toStringAsFixed(1)} hPa/3j';
      } else if (weather.pressureHpa < 1004 && weather.pressureHpa > 995) {
        presPts = 10;
        presDetail = 'Tekanan rendah (${weather.pressureHpa.toStringAsFixed(0)} hPa)';
      }
    } else {
      presDetail = 'BMP180 belum aktif';
    }
    totalPts += presPts;
    signals.add(
      SensorFusionSignal(
        sensorName: 'BMP180',
        reading: weather.pressureHpa > 800
            ? '${weather.pressureHpa.toStringAsFixed(1)} hPa'
            : 'N/A',
        contributionPts: presPts,
        maxPts: 32,
        triggered: presPts >= 11,
        detail: presDetail,
      ),
    );

    // 2. DHT22 Humidity Saturation (max 22 pts)
    double humPts = 0.0;
    String humDetail = 'Kelembapan normal';
    if (weather.humidityPct >= 88) {
      humPts = 22;
      humDetail = 'Udara jenuh uap air (${weather.humidityPct.toStringAsFixed(0)}%)';
    } else if (weather.humidityPct >= 78) {
      humPts = 14;
      humDetail = 'Kelembapan meningkat (${weather.humidityPct.toStringAsFixed(0)}%)';
    } else if (weather.humidityPct >= 70) {
      humPts = 6;
      humDetail = 'Cukup lembap';
    }
    totalPts += humPts;
    signals.add(
      SensorFusionSignal(
        sensorName: 'DHT22',
        reading: '${weather.humidityPct.toStringAsFixed(0)}% RH',
        contributionPts: humPts,
        maxPts: 22,
        triggered: humPts >= 14,
        detail: humDetail,
      ),
    );

    // 3. LDR Daytime Sky Darkening (max 18 pts)
    final hour = weather.updatedAt.hour;
    final isDaytime = hour >= 7 && hour <= 17;
    double ldrPts = 0.0;
    String ldrDetail = isDaytime ? 'Cahaya langit terang' : 'Mode malam hari';
    if (isDaytime) {
      if (weather.lightLux < 4000) {
        ldrPts = 18;
        ldrDetail = 'Langit sangat gelap / awan tebal';
      } else if (weather.lightLux < 14000) {
        ldrPts = 11;
        ldrDetail = 'Cahaya meredup (mendung)';
      } else if (weather.lightLux < 25000) {
        ldrPts = 5;
        ldrDetail = 'Sebagian berawan';
      }
    }
    totalPts += ldrPts;
    signals.add(
      SensorFusionSignal(
        sensorName: 'LDR',
        reading: weather.lightLux >= 1000
            ? '${(weather.lightLux / 1000).toStringAsFixed(1)}k lux'
            : '${weather.lightLux.toStringAsFixed(0)} lux',
        contributionPts: ldrPts,
        maxPts: 18,
        triggered: ldrPts >= 11,
        detail: ldrDetail,
      ),
    );

    // 4. Anemometer Gust Front (max 18 pts)
    double windPts = 0.0;
    String windDetail = 'Angin tenang';
    if (weather.windSpeedMs >= 8.0) {
      windPts = 18;
      windDetail = 'Hembusan kencang (${weather.windSpeedMs.toStringAsFixed(1)} m/s)';
    } else if (weather.windSpeedMs >= 4.0) {
      windPts = 12;
      windDetail = 'Angin meningkat (gust front)';
    } else if (weather.windSpeedMs >= 2.2) {
      windPts = 5;
      windDetail = 'Angin sepoi aktif';
    }
    totalPts += windPts;
    signals.add(
      SensorFusionSignal(
        sensorName: 'Anemometer',
        reading: '${weather.windSpeedMs.toStringAsFixed(1)} m/s',
        contributionPts: windPts,
        maxPts: 18,
        triggered: windPts >= 12,
        detail: windDetail,
      ),
    );

    // 5. Rain Sensor FC-37 Direct Trigger (max 30 pts boost)
    double rainPts = 0.0;
    String rainDetail = 'Permukaan sensor kering';
    if (weather.rainDetected || weather.rainIntensityPct >= 20) {
      rainPts = weather.rainIntensityPct >= 60 ? 30 : 22;
      rainDetail =
          'Tetesan air terdeteksi (${weather.rainIntensityPct.toStringAsFixed(0)}%)';
    }
    totalPts += rainPts;
    signals.add(
      SensorFusionSignal(
        sensorName: 'Rain FC-37',
        reading: weather.rainDetected
            ? 'Basah ${weather.rainIntensityPct.toStringAsFixed(0)}%'
            : 'Kering',
        contributionPts: rainPts,
        maxPts: 30,
        triggered: rainPts > 0,
        detail: rainDetail,
      ),
    );

    final score = totalPts.round().clamp(0, 100);
    final activeCount = signals.where((s) => s.triggered).length;

    final level = switch (score) {
      >= 75 => StormRiskLevel.severe,
      >= 50 => StormRiskLevel.warning,
      >= 28 => StormRiskLevel.watch,
      _ => StormRiskLevel.safe,
    };

    final triggeredNames = signals
        .where((s) => s.triggered)
        .map((s) => s.sensorName)
        .toList();

    final summary = switch (level) {
      StormRiskLevel.safe =>
        'Fusi 5 sensor ESP32 menunjukkan atmosfer mikro di sekitar stasiun dalam kondisi tenang.',
      StormRiskLevel.watch =>
        'Terdeteksi awal perubahan cuaca pada ${triggeredNames.isEmpty ? 'sensor lokal' : triggeredNames.join(' & ')}. Pantau kondisi langit.',
      StormRiskLevel.warning =>
        'Konvergensi sinyal ${triggeredNames.join(', ')} mengindikasikan awan hujan lokal sedang terbentuk di sekitar lokasi.',
      StormRiskLevel.severe =>
        'Fusi multi-sensor (${triggeredNames.join(', ')}) mendeteksi hujan aktif atau badai mikro! Segera amankan aktivitas luar ruangan.',
    };

    return MicroStormAssessment(
      riskScore: score,
      level: level,
      summary: summary,
      etaText: weather.rainDetected
          ? 'Hujan sedang berlangsung saat ini'
          : level.etaLabel,
      pressureDelta3h: pressureDelta3h,
      signals: signals,
      activeTriggerCount: activeCount,
    );
  }
}
