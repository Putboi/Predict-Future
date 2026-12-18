import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'bmkg_tembalang_service.dart';

/// Sumber rujukan cuaca eksternal yang sedang aktif di kartu pembanding.
enum ExternalWeatherSource {
  accuWeather,
  bmkgTembalang,
  openMeteoTembalang,
  onDeviceOnly;

  String get title => switch (this) {
    ExternalWeatherSource.accuWeather => 'Rujukan AccuWeather • Tembalang',
    ExternalWeatherSource.bmkgTembalang => 'Rujukan Resmi BMKG • Kel. Tembalang',
    ExternalWeatherSource.openMeteoTembalang =>
      'Rujukan Open-Meteo • Tembalang 214 m',
    ExternalWeatherSource.onDeviceOnly => 'Mode Mandiri • Model AI On-Device',
  };

  String get shortLabel => switch (this) {
    ExternalWeatherSource.accuWeather => 'AccuWeather',
    ExternalWeatherSource.bmkgTembalang => 'BMKG RI',
    ExternalWeatherSource.openMeteoTembalang => 'Open-Meteo',
    ExternalWeatherSource.onDeviceOnly => 'Lokal AI',
  };
}

/// Status ketersediaan kuota/akses AccuWeather (opsional).
enum AccuWeatherStatus {
  active,
  notConfigured,
  quotaExceeded,
  invalidKey,
  unavailable,
  simulatedQuotaExceeded;

  bool get isQuotaExhausted =>
      this == AccuWeatherStatus.quotaExceeded ||
      this == AccuWeatherStatus.simulatedQuotaExceeded;

  String get label => switch (this) {
    AccuWeatherStatus.active => 'AccuWeather Aktif',
    AccuWeatherStatus.notConfigured => 'AccuWeather Opsional (Belum Diisi)',
    AccuWeatherStatus.quotaExceeded => 'Kuota Gratis AccuWeather Habis',
    AccuWeatherStatus.invalidKey => 'API Key AccuWeather Tidak Valid',
    AccuWeatherStatus.unavailable => 'AccuWeather Tidak Terjangkau',
    AccuWeatherStatus.simulatedQuotaExceeded =>
      'Simulasi: Kuota AccuWeather Habis',
  };
}

/// Satu slot prakiraan terstandarisasi dari sumber eksternal mana pun.
class ExternalForecastSlot {
  const ExternalForecastSlot({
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

  Map<String, dynamic> toJson() => {
    'local_datetime': localDatetime.toIso8601String(),
    'temp_c': tempC,
    'humidity_pct': humidityPct,
    'wind_speed_ms': windSpeedMs,
    'wind_dir': windDir,
    'cloud_cover_pct': cloudCoverPct,
    'weather_desc': weatherDesc,
  };

  factory ExternalForecastSlot.fromJson(Map<String, dynamic> json) {
    return ExternalForecastSlot(
      localDatetime:
          DateTime.tryParse(json['local_datetime'] as String? ?? '') ??
          DateTime.now(),
      tempC: (json['temp_c'] as num?)?.toDouble() ?? 0.0,
      humidityPct: (json['humidity_pct'] as num?)?.toDouble() ?? 0.0,
      windSpeedMs: (json['wind_speed_ms'] as num?)?.toDouble() ?? 0.0,
      windDir: json['wind_dir'] as String? ?? '-',
      cloudCoverPct: (json['cloud_cover_pct'] as num?)?.toInt() ?? 0,
      weatherDesc: json['weather_desc'] as String? ?? 'Berawan',
    );
  }
}

/// Hasil rujukan eksternal tangguh dengan informasi failover yang transparan.
class ExternalWeatherReference {
  const ExternalWeatherReference({
    required this.activeSource,
    required this.accuWeatherStatus,
    required this.locationLabel,
    required this.sourceAttribution,
    required this.fetchedAt,
    this.fromCache = false,
    this.fallbackNotice,
    this.currentSlot,
    this.upcomingSlots = const [],
  });

  final ExternalWeatherSource activeSource;
  final AccuWeatherStatus accuWeatherStatus;
  final String locationLabel;
  final String sourceAttribution;
  final DateTime fetchedAt;
  final bool fromCache;
  final String? fallbackNotice;
  final ExternalForecastSlot? currentSlot;
  final List<ExternalForecastSlot> upcomingSlots;

  bool get hasForecastData => currentSlot != null;
}

/// Layanan rujukan cuaca eksternal multi-sumber dengan Auto-Fallback:
///
/// 1. Tier 1: AccuWeather Tembalang (opsional, pakai cache 3 jam untuk hemat kuota gratis).
///    Bila API key kosong, kuota gratis habis (HTTP 429/503), atau error ->
/// 2. Tier 2: BMKG RI Publik Resmi Kel. Tembalang (`adm4 = 33.74.10.1006`,
///    100% gratis tanpa API key & tanpa batas kuota).
/// 3. Tier 3: Open-Meteo Live Tembalang (`-7.052°, 110.440°`, 100% gratis tanpa API key).
/// 4. Tier 4: Mode Mandiri On-Device (prakiraan 7 hari & 48 jam tetap berjalan penuh
///    dari model Hybrid Linear-Boosted GBDT lokal walau tanpa internet).
class ExternalWeatherReferenceService {
  ExternalWeatherReferenceService({
    Dio? dio,
    BmkgTembalangService? bmkgService,
    SharedPreferences? prefs,
  }) : _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 10),
             ),
           ),
       _bmkgService = bmkgService ?? BmkgTembalangService(dio: dio),
       _prefs = prefs;

  static const String _cacheKey = 'accuweather_tembalang_cache_v1';
  static const String _locKeyPref = 'accuweather_tembalang_loc_key_v1';
  static const Duration _accuCacheTtl = Duration(hours: 3);

  static const String openMeteoLiveUrl =
      'https://api.open-meteo.com/v1/forecast'
      '?latitude=-7.052&longitude=110.440&elevation=214'
      '&hourly=temperature_2m,relative_humidity_2m,wind_speed_10m,cloud_cover,weather_code'
      '&wind_speed_unit=ms&timezone=Asia%2FJakarta&forecast_days=2';

  final Dio _dio;
  final BmkgTembalangService _bmkgService;
  final SharedPreferences? _prefs;

  Future<ExternalWeatherReference> fetchTembalangReference({
    String accuWeatherApiKey = '',
    bool simulateAccuWeatherQuotaExceeded = false,
    bool forceRefresh = false,
  }) async {
    var accuStatus = AccuWeatherStatus.notConfigured;

    // ------------------------------------------------------------------
    // TIER 1: AccuWeather Tembalang (Opsional + Cache 3 Jam + Auto-Detect Kuota)
    // ------------------------------------------------------------------
    if (simulateAccuWeatherQuotaExceeded) {
      accuStatus = AccuWeatherStatus.simulatedQuotaExceeded;
    } else if (accuWeatherApiKey.trim().isNotEmpty) {
      final accuResult = await _tryFetchAccuWeather(
        apiKey: accuWeatherApiKey.trim(),
        forceRefresh: forceRefresh,
      );
      if (accuResult.reference != null) {
        return accuResult.reference!;
      }
      accuStatus = accuResult.status;
    }

    // ------------------------------------------------------------------
    // TIER 2: BMKG RI Publik Resmi Kel. Tembalang (Gratis, Tanpa API Key)
    // ------------------------------------------------------------------
    final bmkg = await _bmkgService.fetchTembalang();
    if (bmkg != null) {
      final slots = bmkg.upcomingSlots
          .map(
            (s) => ExternalForecastSlot(
              localDatetime: s.localDatetime,
              tempC: s.tempC,
              humidityPct: s.humidityPct,
              windSpeedMs: s.windSpeedMs,
              windDir: s.windDir,
              cloudCoverPct: s.cloudCoverPct,
              weatherDesc: s.weatherDesc,
            ),
          )
          .toList();
      final cur = ExternalForecastSlot(
        localDatetime: bmkg.currentSlot.localDatetime,
        tempC: bmkg.currentSlot.tempC,
        humidityPct: bmkg.currentSlot.humidityPct,
        windSpeedMs: bmkg.currentSlot.windSpeedMs,
        windDir: bmkg.currentSlot.windDir,
        cloudCoverPct: bmkg.currentSlot.cloudCoverPct,
        weatherDesc: bmkg.currentSlot.weatherDesc,
      );
      return ExternalWeatherReference(
        activeSource: ExternalWeatherSource.bmkgTembalang,
        accuWeatherStatus: accuStatus,
        locationLabel: '${bmkg.locationLabel} (${bmkg.adm4Code})',
        sourceAttribution:
            'Sumber aktif: BMKG Republik Indonesia (api.bmkg.go.id • Gratis tanpa API key)',
        fetchedAt: bmkg.fetchedAt,
        fallbackNotice: _buildFallbackNotice(
          accuStatus: accuStatus,
          activeSource: ExternalWeatherSource.bmkgTembalang,
        ),
        currentSlot: cur,
        upcomingSlots: slots,
      );
    }

    // ------------------------------------------------------------------
    // TIER 3: Open-Meteo Live Tembalang 214 m (Gratis, Tanpa API Key)
    // ------------------------------------------------------------------
    final openMeteo = await _tryFetchOpenMeteo(accuStatus);
    if (openMeteo != null) {
      return openMeteo;
    }

    // ------------------------------------------------------------------
    // TIER 4: Mode Mandiri On-Device Hybrid GBDT (100% Offline Safe)
    // ------------------------------------------------------------------
    return ExternalWeatherReference(
      activeSource: ExternalWeatherSource.onDeviceOnly,
      accuWeatherStatus: accuStatus,
      locationLabel: 'Tembalang, Semarang (-7.052°S, 110.440°E, 214 m)',
      sourceAttribution:
          'Engine utama: Hybrid Linear-Boosted GBDT On-Device (BMKG WMO 96839 + Open-Meteo 214 m)',
      fetchedAt: DateTime.now(),
      fallbackNotice: accuStatus.isQuotaExhausted
          ? 'Kuota gratis AccuWeather habis & koneksi rujukan sedang offline. Prakiraan 7 hari & 48 jam tetap berjalan normal 100% dari Model AI On-Device.'
          : 'Rujukan online sedang tidak terjangkau. Prakiraan 7 hari & 48 jam tetap berjalan penuh 100% secara lokal dari Model AI On-Device.',
    );
  }

  Future<({ExternalWeatherReference? reference, AccuWeatherStatus status})>
  _tryFetchAccuWeather({
    required String apiKey,
    required bool forceRefresh,
  }) async {
    // Cek cache 3 jam agar kuota gratis AccuWeather (50 req/hari) tetap awet.
    if (!forceRefresh) {
      final cached = _loadAccuCache();
      if (cached != null) {
        return (reference: cached, status: AccuWeatherStatus.active);
      }
    }

    try {
      var locationKey = _prefs?.getString(_locKeyPref);
      if (locationKey == null || locationKey.isEmpty) {
        final locResp = await _dio.get<dynamic>(
          'https://dataservice.accuweather.com/locations/v1/cities/geoposition/search',
          queryParameters: {
            'apikey': apiKey,
            'q': '-7.052,110.440',
            'language': 'id-id',
          },
        );
        final locData = locResp.data;
        if (locData is Map<String, dynamic>) {
          locationKey = locData['Key']?.toString();
          if (locationKey != null && locationKey.isNotEmpty) {
            await _prefs?.setString(_locKeyPref, locationKey);
          }
        }
      }
      if (locationKey == null || locationKey.isEmpty) {
        return (reference: null, status: AccuWeatherStatus.unavailable);
      }

      final fcResp = await _dio.get<dynamic>(
        'https://dataservice.accuweather.com/forecasts/v1/hourly/12hour/$locationKey',
        queryParameters: {
          'apikey': apiKey,
          'metric': 'true',
          'details': 'true',
          'language': 'id-id',
        },
      );
      final rawList = fcResp.data;
      if (rawList is! List<dynamic> || rawList.isEmpty) {
        return (reference: null, status: AccuWeatherStatus.unavailable);
      }

      final slots = <ExternalForecastSlot>[];
      for (final item in rawList.take(6)) {
        if (item is! Map<String, dynamic>) continue;
        final dtRaw = item['DateTime'] as String? ?? '';
        final dt = DateTime.tryParse(dtRaw)?.toLocal() ?? DateTime.now();
        final tempObj = item['Temperature'] as Map<String, dynamic>?;
        final windObj = item['Wind'] as Map<String, dynamic>?;
        final windSpeedObj = windObj?['Speed'] as Map<String, dynamic>?;
        final windDirObj = windObj?['Direction'] as Map<String, dynamic>?;
        final windKmh = (windSpeedObj?['Value'] as num?)?.toDouble() ?? 0.0;
        slots.add(
          ExternalForecastSlot(
            localDatetime: dt,
            tempC: (tempObj?['Value'] as num?)?.toDouble() ?? 0.0,
            humidityPct: (item['RelativeHumidity'] as num?)?.toDouble() ?? 0.0,
            windSpeedMs: double.parse((windKmh / 3.6).toStringAsFixed(1)),
            windDir: windDirObj?['Localized'] as String? ?? '-',
            cloudCoverPct: (item['CloudCover'] as num?)?.toInt() ?? 0,
            weatherDesc: item['IconPhrase'] as String? ?? 'Berawan',
          ),
        );
      }

      if (slots.isEmpty) {
        return (reference: null, status: AccuWeatherStatus.unavailable);
      }

      final refObj = ExternalWeatherReference(
        activeSource: ExternalWeatherSource.accuWeather,
        accuWeatherStatus: AccuWeatherStatus.active,
        locationLabel: 'Tembalang, Kota Semarang (Key $locationKey)',
        sourceAttribution:
            'Sumber aktif: AccuWeather (Cache 3 jam • Auto-fallback BMKG RI siaga)',
        fetchedAt: DateTime.now(),
        currentSlot: slots.first,
        upcomingSlots: slots.take(5).toList(),
      );
      await _saveAccuCache(refObj);
      return (reference: refObj, status: AccuWeatherStatus.active);
    } on DioException catch (e) {
      final code = e.response?.statusCode ?? 0;
      final bodyText = (e.response?.data?.toString() ?? '').toLowerCase();
      if (code == 429 ||
          code == 503 ||
          bodyText.contains('exceeded') ||
          bodyText.contains('quota')) {
        return (reference: null, status: AccuWeatherStatus.quotaExceeded);
      }
      if (code == 401 || code == 403 || bodyText.contains('unauthorized')) {
        return (reference: null, status: AccuWeatherStatus.invalidKey);
      }
      return (reference: null, status: AccuWeatherStatus.unavailable);
    } catch (_) {
      return (reference: null, status: AccuWeatherStatus.unavailable);
    }
  }

  Future<ExternalWeatherReference?> _tryFetchOpenMeteo(
    AccuWeatherStatus accuStatus,
  ) async {
    try {
      final resp = await _dio.get<dynamic>(openMeteoLiveUrl);
      final root = resp.data;
      if (root is! Map<String, dynamic>) return null;
      final hourly = root['hourly'] as Map<String, dynamic>?;
      if (hourly == null) return null;

      final times = hourly['time'] as List<dynamic>? ?? const [];
      final temps = hourly['temperature_2m'] as List<dynamic>? ?? const [];
      final rhs = hourly['relative_humidity_2m'] as List<dynamic>? ?? const [];
      final winds = hourly['wind_speed_10m'] as List<dynamic>? ?? const [];
      final clouds = hourly['cloud_cover'] as List<dynamic>? ?? const [];
      final codes = hourly['weather_code'] as List<dynamic>? ?? const [];
      if (times.isEmpty) return null;

      final slots = <ExternalForecastSlot>[];
      for (var i = 0; i < times.length; i++) {
        final dt = DateTime.tryParse(times[i].toString());
        if (dt == null) continue;
        final wmoCode = i < codes.length ? (codes[i] as num?)?.toInt() ?? 2 : 2;
        slots.add(
          ExternalForecastSlot(
            localDatetime: dt,
            tempC: i < temps.length ? (temps[i] as num?)?.toDouble() ?? 0.0 : 0.0,
            humidityPct: i < rhs.length ? (rhs[i] as num?)?.toDouble() ?? 0.0 : 0.0,
            windSpeedMs:
                i < winds.length ? (winds[i] as num?)?.toDouble() ?? 0.0 : 0.0,
            windDir: '-',
            cloudCoverPct:
                i < clouds.length ? (clouds[i] as num?)?.toInt() ?? 0 : 0,
            weatherDesc: _wmoCodeToIndonesian(wmoCode),
          ),
        );
      }
      if (slots.isEmpty) return null;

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

      final upcoming = <ExternalForecastSlot>[];
      for (var step = 0; step < 5; step++) {
        final idx = bestIdx + step * 3;
        if (idx < slots.length) {
          upcoming.add(slots[idx]);
        }
      }

      return ExternalWeatherReference(
        activeSource: ExternalWeatherSource.openMeteoTembalang,
        accuWeatherStatus: accuStatus,
        locationLabel: 'Tembalang, Semarang (-7.052°S, 110.440°E • 214 mdpl)',
        sourceAttribution:
            'Sumber aktif: Open-Meteo (ERA5/ECMWF • Gratis tanpa API key)',
        fetchedAt: DateTime.now(),
        fallbackNotice: _buildFallbackNotice(
          accuStatus: accuStatus,
          activeSource: ExternalWeatherSource.openMeteoTembalang,
        ),
        currentSlot: slots[bestIdx],
        upcomingSlots: upcoming,
      );
    } catch (_) {
      return null;
    }
  }

  String? _buildFallbackNotice({
    required AccuWeatherStatus accuStatus,
    required ExternalWeatherSource activeSource,
  }) {
    final targetName = activeSource == ExternalWeatherSource.bmkgTembalang
        ? 'BMKG RI Kel. Tembalang'
        : 'Open-Meteo Tembalang 214 m';
    return switch (accuStatus) {
      AccuWeatherStatus.quotaExceeded =>
        'Kuota gratis AccuWeather habis — otomatis beralih ke $targetName (gratis tanpa API key). Aplikasi tetap berjalan normal.',
      AccuWeatherStatus.simulatedQuotaExceeded =>
        'Simulasi kuota AccuWeather habis aktif — otomatis beralih ke $targetName tanpa mengganggu prediksi 7 hari.',
      AccuWeatherStatus.invalidKey =>
        'API key AccuWeather tidak valid — otomatis beralih ke $targetName agar aplikasi tetap berjalan normal.',
      AccuWeatherStatus.unavailable =>
        'AccuWeather sedang tidak terjangkau — otomatis beralih ke $targetName.',
      AccuWeatherStatus.notConfigured =>
        'Rujukan gratis tanpa API key aktif ($targetName). AccuWeather bersifat opsional dan tidak memengaruhi prediksi lokal.',
      AccuWeatherStatus.active => null,
    };
  }

  Future<void> _saveAccuCache(ExternalWeatherReference ref) async {
    if (_prefs == null || ref.currentSlot == null) return;
    final payload = {
      'fetched_at': ref.fetchedAt.toIso8601String(),
      'location_label': ref.locationLabel,
      'current': ref.currentSlot!.toJson(),
      'upcoming': ref.upcomingSlots.map((e) => e.toJson()).toList(),
    };
    await _prefs.setString(_cacheKey, jsonEncode(payload));
  }

  ExternalWeatherReference? _loadAccuCache() {
    final raw = _prefs?.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final fetchedAt = DateTime.tryParse(map['fetched_at'] as String? ?? '');
      if (fetchedAt == null ||
          DateTime.now().difference(fetchedAt) > _accuCacheTtl) {
        return null;
      }
      final currentMap = map['current'] as Map<String, dynamic>?;
      if (currentMap == null) return null;
      final upcomingRaw = map['upcoming'] as List<dynamic>? ?? const [];
      return ExternalWeatherReference(
        activeSource: ExternalWeatherSource.accuWeather,
        accuWeatherStatus: AccuWeatherStatus.active,
        locationLabel:
            map['location_label'] as String? ?? 'Tembalang, Kota Semarang',
        sourceAttribution:
            'Sumber aktif: AccuWeather (Cache hemat kuota 3 jam • Auto-fallback BMKG RI)',
        fetchedAt: fetchedAt,
        fromCache: true,
        currentSlot: ExternalForecastSlot.fromJson(currentMap),
        upcomingSlots: upcomingRaw
            .whereType<Map<String, dynamic>>()
            .map(ExternalForecastSlot.fromJson)
            .toList(),
      );
    } catch (_) {
      return null;
    }
  }

  static String _wmoCodeToIndonesian(int code) {
    if (code == 0) return 'Cerah';
    if (code <= 2) return 'Cerah Berawan';
    if (code == 3) return 'Berawan';
    if (code <= 48) return 'Berkabut';
    if (code <= 57) return 'Gerimis';
    if (code <= 63) return 'Hujan Ringan';
    if (code <= 67) return 'Hujan Sedang';
    if (code <= 82) return 'Hujan Lokal';
    if (code >= 95) return 'Badai Petir';
    return 'Berawan';
  }
}
