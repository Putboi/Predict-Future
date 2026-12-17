import 'package:dio/dio.dart';

/// Ringkasan satu slot prakiraan cuaca resmi BMKG (interval 3 jam).
class BmkgForecastSlot {
  const BmkgForecastSlot({
    required this.localDatetime,
    required this.tempC,
    required this.humidityPct,
    required this.windSpeedMs,
    required this.windDir,
    required this.cloudCoverPct,
    required this.weatherDesc,
  });

  final DateTime localDatetime;
  final double tempC;
  final double humidityPct;
  final double windSpeedMs;
  final String windDir;
  final int cloudCoverPct;
  final String weatherDesc;
}

/// Rangkuman data rujukan resmi BMKG Publik untuk Kelurahan Tembalang, Semarang.
class BmkgTembalangSnapshot {
  const BmkgTembalangSnapshot({
    required this.adm4Code,
    required this.locationLabel,
    required this.fetchedAt,
    required this.currentSlot,
    required this.upcomingSlots,
  });

  final String adm4Code;
  final String locationLabel;
  final DateTime fetchedAt;
  final BmkgForecastSlot currentSlot;
  final List<BmkgForecastSlot> upcomingSlots;
}

/// Client resmi API Publik BMKG (tanpa API key) khusus Kelurahan Tembalang,
/// Kecamatan Tembalang, Kota Semarang (kode wilayah adm4 = 33.74.10.1006).
class BmkgTembalangService {
  BmkgTembalangService({Dio? dio})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 10),
              receiveTimeout: const Duration(seconds: 10),
            ),
          );

  static const String tembalangAdm4 = '33.74.10.1006';
  static const String endpointUrl =
      'https://api.bmkg.go.id/publik/prakiraan-cuaca?adm4=$tembalangAdm4';

  final Dio _dio;

  Future<BmkgTembalangSnapshot?> fetchTembalang() async {
    try {
      final resp = await _dio.get<dynamic>(
        endpointUrl,
        options: Options(
          headers: const {'User-Agent': 'PredictFuture-IoT/1.4'},
        ),
      );
      final root = resp.data;
      if (root is! Map<String, dynamic>) return null;

      final lokasi = root['lokasi'] as Map<String, dynamic>? ?? const {};
      final desa = lokasi['desa'] as String? ?? 'Tembalang';
      final kec = lokasi['kecamatan'] as String? ?? 'Tembalang';
      final kota = lokasi['kotkab'] as String? ?? 'Kota Semarang';

      final dataList = root['data'] as List<dynamic>?;
      if (dataList == null || dataList.isEmpty) return null;
      final firstData = dataList.first;
      if (firstData is! Map<String, dynamic>) return null;
      final cuacaDays = firstData['cuaca'] as List<dynamic>?;
      if (cuacaDays == null || cuacaDays.isEmpty) return null;

      final slots = <BmkgForecastSlot>[];
      for (final dayGroup in cuacaDays) {
        if (dayGroup is! List<dynamic>) continue;
        for (final item in dayGroup) {
          if (item is! Map<String, dynamic>) continue;
          final localStr = (item['local_datetime'] as String? ?? '').replaceAll(
            ' ',
            'T',
          );
          final dt = DateTime.tryParse(localStr);
          if (dt == null) continue;
          final wsKmh = (item['ws'] as num?)?.toDouble() ?? 0.0;
          slots.add(
            BmkgForecastSlot(
              localDatetime: dt,
              tempC: (item['t'] as num?)?.toDouble() ?? 0.0,
              humidityPct: (item['hu'] as num?)?.toDouble() ?? 0.0,
              windSpeedMs: double.parse((wsKmh / 3.6).toStringAsFixed(1)),
              windDir: item['wd'] as String? ?? '-',
              cloudCoverPct: (item['tcc'] as num?)?.toInt() ?? 0,
              weatherDesc: item['weather_desc'] as String? ?? 'Berawan',
            ),
          );
        }
      }
      if (slots.isEmpty) return null;

      slots.sort((a, b) => a.localDatetime.compareTo(b.localDatetime));
      final now = DateTime.now();
      var bestIdx = 0;
      var bestDiff = slots.first.localDatetime.difference(now).abs();
      for (var i = 1; i < slots.length; i++) {
        final diff = slots[i].localDatetime.difference(now).abs();
        if (diff < bestDiff) {
          bestDiff = diff;
          bestIdx = i;
        }
      }

      final upcoming = slots.skip(bestIdx).take(5).toList();
      return BmkgTembalangSnapshot(
        adm4Code: tembalangAdm4,
        locationLabel: 'Kel. $desa, Kec. $kec, $kota',
        fetchedAt: DateTime.now(),
        currentSlot: slots[bestIdx],
        upcomingSlots: upcoming,
      );
    } catch (_) {
      return null;
    }
  }
}
