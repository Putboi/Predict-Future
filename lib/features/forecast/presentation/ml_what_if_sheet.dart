import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/ml/weather_ml_predictor.dart';
import '../../../shared/models/current_weather.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/forecasts.dart';
import '../../../shared/widgets/daily_forecast_tile.dart';
import '../../../shared/widgets/explainable_ai_card.dart';
import '../../../shared/widgets/glass_card.dart';

/// Bottom sheet interaktif "Lab Simulasi What-If ML":
/// Mengubah input sensor (DHT22, BMP180, Anemometer, Rain) dan langsung
/// menjalankan model GBDT on-device untuk memperbarui prediksi 7 hari real-time.
Future<void> showMlWhatIfSheet(
  BuildContext context, {
  required CurrentWeather? initialWeather,
  required TemperatureUnit temperatureUnit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.88,
      minChildSize: 0.55,
      maxChildSize: 0.96,
      expand: false,
      builder: (context, scrollController) => _MlWhatIfSheetBody(
        initialWeather: initialWeather,
        temperatureUnit: temperatureUnit,
        scrollController: scrollController,
      ),
    ),
  );
}

class _MlWhatIfSheetBody extends ConsumerStatefulWidget {
  const _MlWhatIfSheetBody({
    required this.initialWeather,
    required this.temperatureUnit,
    required this.scrollController,
  });

  final CurrentWeather? initialWeather;
  final TemperatureUnit temperatureUnit;
  final ScrollController scrollController;

  @override
  ConsumerState<_MlWhatIfSheetBody> createState() => _MlWhatIfSheetBodyState();
}

class _MlWhatIfSheetBodyState extends ConsumerState<_MlWhatIfSheetBody> {
  late double _tempC;
  late double _humidityPct;
  late double _pressureHpa;
  late double _pressureDelta;
  late double _windMs;
  late bool _rainNow;

  DailyForecastBundle? _prediction;
  MlPredictionExplanation? _explanation;
  bool _loading = true;
  int _latencyMs = 0;

  @override
  void initState() {
    super.initState();
    final w = widget.initialWeather;
    _tempC = (w?.temperatureC ?? 30.5).clamp(18.0, 40.0);
    _humidityPct = (w?.humidityPct ?? 72.0).clamp(30.0, 100.0);
    _pressureHpa = (w != null && w.pressureHpa > 800 ? w.pressureHpa : 1009.0)
        .clamp(995.0, 1022.0);
    _pressureDelta = 0.0;
    _windMs = (w?.windSpeedMs ?? 2.2).clamp(0.0, 15.0);
    _rainNow = w?.rainDetected ?? false;
    _runPrediction();
  }

  Future<void> _runPrediction() async {
    final sw = Stopwatch()..start();
    final predictor = ref.read(weatherMlPredictorProvider);
    final synthetic = CurrentWeather(
      stationId: widget.initialWeather?.stationId ?? 'STN-001',
      stationName: 'Simulasi Sensor ESP32',
      isOnline: true,
      updatedAt: DateTime.now(),
      temperatureC: _tempC,
      feelsLikeC: _tempC + 2.0,
      humidityPct: _humidityPct,
      pressureHpa: _pressureHpa,
      windSpeedMs: _windMs,
      lightLux: _rainNow ? 6000 : 48000,
      rainDetected: _rainNow,
      rainIntensityPct: _rainNow ? 70 : 0,
      condition: _rainNow ? WeatherCondition.rain : WeatherCondition.cloudy,
      conditionLabel: _rainNow ? 'Hujan' : 'Berawan',
      todayMinC: (_tempC - 4.5).clamp(16.0, 35.0),
      todayMaxC: (_tempC + 2.5).clamp(22.0, 42.0),
    );

    final bundle = await predictor.predictDaily(
      current: synthetic,
      pressureDelta24h: _pressureDelta,
      days: 7,
    );
    final explanation = await predictor.explainDailyPrediction(
      current: synthetic,
      pressureDelta24h: _pressureDelta,
      horizonDay: 1,
    );
    sw.stop();

    if (!mounted) return;
    setState(() {
      _prediction = bundle;
      _explanation = explanation;
      _loading = false;
      _latencyMs = sw.elapsedMilliseconds;
    });
  }

  void _applyPreset({
    required double temp,
    required double hum,
    required double pres,
    required double delta,
    required double wind,
    required bool rain,
  }) {
    setState(() {
      _tempC = temp;
      _humidityPct = hum;
      _pressureHpa = pres;
      _pressureDelta = delta;
      _windMs = wind;
      _rainNow = rain;
    });
    _runPrediction();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final days = _prediction?.days ?? const <DailyForecast>[];

    return ListView(
      controller: widget.scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.science_rounded,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lab Simulasi "What-If" ML',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Geser nilai sensor ESP32 → prediksi GBDT 7 hari berubah real-time',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ),
            if (!_loading)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.successOf(brightness).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '${_latencyMs}ms',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.successOf(brightness),
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.wb_sunny_rounded, size: 16),
              label: const Text('Cerah Terik'),
              onPressed: () => _applyPreset(
                temp: 33.5,
                hum: 56,
                pres: 1013.5,
                delta: 1.5,
                wind: 1.8,
                rain: false,
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.cloud_rounded, size: 16),
              label: const Text('Mendung Lembap'),
              onPressed: () => _applyPreset(
                temp: 28.0,
                hum: 84,
                pres: 1007.5,
                delta: -1.8,
                wind: 2.8,
                rain: false,
              ),
            ),
            ActionChip(
              avatar: const Icon(Icons.thunderstorm_rounded, size: 16),
              label: const Text('Tekanan Turun / Hujan'),
              onPressed: () => _applyPreset(
                temp: 25.2,
                hum: 93,
                pres: 1002.0,
                delta: -4.2,
                wind: 6.5,
                rain: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        GlassCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          blur: false,
          child: Column(
            children: [
              _SliderRow(
                icon: Icons.thermostat_rounded,
                color: parameterColor(SensorParameter.temperature),
                label: 'Suhu (DHT22)',
                valueText: '${_tempC.toStringAsFixed(1)} °C',
                value: _tempC,
                min: 18,
                max: 40,
                onChanged: (v) {
                  setState(() => _tempC = v);
                  _runPrediction();
                },
              ),
              _SliderRow(
                icon: Icons.water_drop_rounded,
                color: parameterColor(SensorParameter.humidity),
                label: 'Kelembapan (DHT22)',
                valueText: '${_humidityPct.toStringAsFixed(0)} %',
                value: _humidityPct,
                min: 30,
                max: 100,
                onChanged: (v) {
                  setState(() => _humidityPct = v);
                  _runPrediction();
                },
              ),
              _SliderRow(
                icon: Icons.speed_rounded,
                color: parameterColor(SensorParameter.pressure),
                label: 'Tekanan (BMP180)',
                valueText: '${_pressureHpa.toStringAsFixed(1)} hPa',
                value: _pressureHpa,
                min: 995,
                max: 1022,
                onChanged: (v) {
                  setState(() => _pressureHpa = v);
                  _runPrediction();
                },
              ),
              _SliderRow(
                icon: Icons.trending_down_rounded,
                color: theme.colorScheme.primary,
                label: 'Tren Tekanan 24j (ΔP)',
                valueText:
                    '${_pressureDelta >= 0 ? '+' : ''}${_pressureDelta.toStringAsFixed(1)} hPa',
                value: _pressureDelta,
                min: -6,
                max: 6,
                onChanged: (v) {
                  setState(() => _pressureDelta = v);
                  _runPrediction();
                },
              ),
              _SliderRow(
                icon: Icons.air_rounded,
                color: parameterColor(SensorParameter.wind),
                label: 'Angin (Anemometer)',
                valueText: '${_windMs.toStringAsFixed(1)} m/s',
                value: _windMs,
                min: 0,
                max: 15,
                onChanged: (v) {
                  setState(() => _windMs = v);
                  _runPrediction();
                },
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                secondary: Icon(
                  Icons.umbrella_rounded,
                  color: parameterColor(SensorParameter.rain),
                ),
                title: const Text('Hujan terdeteksi sekarang (FC-37)'),
                value: _rainNow,
                onChanged: (v) {
                  setState(() => _rainNow = v);
                  _runPrediction();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Icons.auto_awesome_rounded,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 6),
            Text(
              'Hasil Prediksi GBDT 7 Hari ke Depan',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          GlassCard(
            padding: EdgeInsets.zero,
            blur: false,
            child: Column(
              children: [
                for (var i = 0; i < days.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  DailyForecastTile(
                    day: days[i],
                    temperatureUnit: widget.temperatureUnit,
                    confidenceLabel: i < 3 ? 'Tinggi' : 'Sedang',
                  ),
                ],
              ],
            ),
          ),
        if (_explanation != null) ...[
          const SizedBox(height: 14),
          ExplainableAiCard(explanation: _explanation!),
        ],
        if (_prediction != null) ...[
          const SizedBox(height: 10),
          Text(
            'Dihitung on-device menggunakan ${_prediction!.modelVersion} '
            '• rata-rata peluang hujan 7 hari: '
            '${(days.map((d) => d.rainProbabilityPct).reduce((a, b) => a + b) / days.length).toStringAsFixed(0)}% '
            '• suhu rata-rata ${formatTemperature(days.map((d) => d.tempAvgC).reduce((a, b) => a + b) / days.length, widget.temperatureUnit)}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary(brightness),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.valueText,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String valueText;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              valueText,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: AppTypography.tabular,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
            activeTrackColor: color,
            thumbColor: color,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
