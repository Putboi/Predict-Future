import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:predict/shared/data/bmkg_tembalang_service.dart';
import 'package:predict/shared/data/external_weather_reference_service.dart';

class _FakeBmkgService extends BmkgTembalangService {
  _FakeBmkgService(this.snapshot);

  final BmkgTembalangSnapshot? snapshot;

  @override
  Future<BmkgTembalangSnapshot?> fetchTembalang() async => snapshot;
}

class _StubHttpAdapter implements HttpClientAdapter {
  _StubHttpAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }
}

BmkgTembalangSnapshot _sampleBmkgSnapshot() {
  final now = DateTime(2026, 12, 18, 15, 0);
  final slot = BmkgForecastSlot(
    localDatetime: now,
    tempC: 29.0,
    humidityPct: 74.0,
    windSpeedMs: 2.5,
    windDir: 'NW',
    cloudCoverPct: 60,
    weatherDesc: 'Berawan',
  );
  return BmkgTembalangSnapshot(
    adm4Code: '33.74.10.1006',
    locationLabel: 'Kel. Tembalang, Kec. Tembalang, Kota Semarang',
    fetchedAt: now,
    currentSlot: slot,
    upcomingSlots: [slot],
  );
}

void main() {
  group('ExternalWeatherReferenceService Auto-Fallback', () {
    test(
      'AccuWeather HTTP 503 quota exceeded otomatis fallback ke BMKG RI Tembalang tanpa error',
      () async {
        final dio = Dio()
          ..httpClientAdapter = _StubHttpAdapter((options) {
            return ResponseBody.fromString(
              '{"Code":"ServiceUnavailable","Message":"The allowed number of requests has been exceeded."}',
              503,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          });

        final service = ExternalWeatherReferenceService(
          dio: dio,
          bmkgService: _FakeBmkgService(_sampleBmkgSnapshot()),
        );

        final result = await service.fetchTembalangReference(
          accuWeatherApiKey: 'dummy-free-key',
        );

        expect(result.activeSource, ExternalWeatherSource.bmkgTembalang);
        expect(result.accuWeatherStatus, AccuWeatherStatus.quotaExceeded);
        expect(result.hasForecastData, isTrue);
        expect(result.currentSlot!.tempC, 29.0);
        expect(result.fallbackNotice, contains('Kuota gratis AccuWeather habis'));
      },
    );

    test(
      'Simulasi kuota AccuWeather habis langsung fallback ke BMKG RI Tembalang',
      () async {
        final service = ExternalWeatherReferenceService(
          bmkgService: _FakeBmkgService(_sampleBmkgSnapshot()),
        );

        final result = await service.fetchTembalangReference(
          accuWeatherApiKey: 'dummy-free-key',
          simulateAccuWeatherQuotaExceeded: true,
        );

        expect(result.activeSource, ExternalWeatherSource.bmkgTembalang);
        expect(
          result.accuWeatherStatus,
          AccuWeatherStatus.simulatedQuotaExceeded,
        );
        expect(result.hasForecastData, isTrue);
        expect(result.fallbackNotice, contains('BMKG RI'));
      },
    );

    test(
      'Bila AccuWeather & BMKG gagal, otomatis fallback ke Open-Meteo Tembalang',
      () async {
        final dio = Dio()
          ..httpClientAdapter = _StubHttpAdapter((options) {
            if (options.uri.host.contains('accuweather')) {
              return ResponseBody.fromString('{"Message":"Quota exceeded"}', 429);
            }
            return ResponseBody.fromString(
              '{"hourly":{"time":["2026-12-18T15:00"],"temperature_2m":[28.4],"relative_humidity_2m":[76],"wind_speed_10m":[2.1],"cloud_cover":[50],"weather_code":[2]}}',
              200,
              headers: {
                Headers.contentTypeHeader: ['application/json'],
              },
            );
          });

        final service = ExternalWeatherReferenceService(
          dio: dio,
          bmkgService: _FakeBmkgService(null),
        );

        final result = await service.fetchTembalangReference(
          accuWeatherApiKey: 'dummy-free-key',
        );

        expect(result.activeSource, ExternalWeatherSource.openMeteoTembalang);
        expect(result.accuWeatherStatus, AccuWeatherStatus.quotaExceeded);
        expect(result.hasForecastData, isTrue);
        expect(result.currentSlot!.tempC, closeTo(28.4, 0.01));
        expect(result.currentSlot!.weatherDesc, 'Cerah Berawan');
      },
    );

    test(
      'Bila semua jaringan offline, kembali ke Mode Mandiri On-Device tanpa crash',
      () async {
        final dio = Dio()
          ..httpClientAdapter = _StubHttpAdapter((options) {
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionError,
            );
          });

        final service = ExternalWeatherReferenceService(
          dio: dio,
          bmkgService: _FakeBmkgService(null),
        );

        final result = await service.fetchTembalangReference(
          simulateAccuWeatherQuotaExceeded: true,
        );

        expect(result.activeSource, ExternalWeatherSource.onDeviceOnly);
        expect(result.hasForecastData, isFalse);
        expect(result.fallbackNotice, contains('Model AI On-Device'));
      },
    );
  });
}
