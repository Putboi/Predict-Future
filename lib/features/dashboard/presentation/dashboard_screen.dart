import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_gradients.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/ml/micro_storm_fusion.dart';
import '../../../shared/models/current_weather.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/forecasts.dart';
import '../../../shared/models/sensor_point.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/animated_number.dart';
import '../../../shared/widgets/daily_forecast_tile.dart';
import '../../../shared/widgets/entrance_animation.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/hourly_strip.dart';
import '../../../shared/widgets/insight_card.dart';
import '../../../shared/widgets/micro_storm_radar_card.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/sensor_metric_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../../shared/widgets/weather_background.dart';
import '../../alerts/presentation/alert_controller.dart';
import '../../forecast/presentation/daily_detail_sheet.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import 'insights.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  Timer? _timer;
  Timer? _clockTimer;
  int _timerSeconds = 5;
  bool _refreshing = false;
  DateTime _nowTick = DateTime.now();

  @override
  void initState() {
    super.initState();
    _timerSeconds = ref.read(settingsControllerProvider).refreshIntervalSec;
    _startTimer(_timerSeconds);
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _nowTick = DateTime.now());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clockTimer?.cancel();
    super.dispose();
  }

  void _startTimer(int seconds) {
    if (_timerSeconds != seconds || _timer == null) {
      _timerSeconds = seconds;
      _timer?.cancel();
      _timer = Timer.periodic(
        Duration(seconds: seconds),
        (_) => _autoRefresh(),
      );
    }
  }

  void _autoRefresh() {
    if (!mounted) return;
    final stationId = ref.read(settingsControllerProvider).selectedStationId;
    ref.invalidate(currentWeatherProvider(stationId));
    ref.invalidate(hourlyForecastProvider((stationId: stationId, hours: 24)));
    ref.invalidate(dailyForecastProvider((stationId: stationId, days: 7)));
  }

  Future<void> _onRefresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    final stationId = ref.read(settingsControllerProvider).selectedStationId;
    try {
      ref.invalidate(currentWeatherProvider(stationId));
      await ref.read(currentWeatherProvider(stationId).future);
      ref.invalidate(hourlyForecastProvider((stationId: stationId, hours: 24)));
      ref.invalidate(dailyForecastProvider((stationId: stationId, days: 7)));
    } catch (_) {
      // The error state is rendered by the provider.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _processAlerts(CurrentWeather weather) async {
    if (!weather.isOnline) return;
    final settings = ref.read(settingsControllerProvider);
    double? pressureDrop;
    try {
      final points = await ref
          .read(weatherRepositoryProvider)
          .getHistory(
            weather.stationId,
            param: SensorParameter.pressure,
            range: HistoryRange.oneDay,
          );
      if (points.isNotEmpty) {
        final target = DateTime.now().subtract(const Duration(hours: 3));
        SensorPoint? reference;
        for (final point in points) {
          if (!point.time.isAfter(target)) reference = point;
        }
        reference ??= points.first;
        pressureDrop = reference.value - weather.pressureHpa;
      }
    } catch (_) {
      // Ignore: pressure trend is optional.
    }
    if (!mounted) return;
    await ref
        .read(alertControllerProvider.notifier)
        .processWeather(
          weather,
          notificationsEnabled: settings.notificationsEnabled,
          pressureDropHpa: pressureDrop,
        );
  }

  void _openChart(SensorParameter parameter) {
    ref.read(selectedChartParamProvider.notifier).state = parameter;
    context.go('/charts');
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final stationId = settings.selectedStationId;
    ref.listen<int>(
      settingsControllerProvider.select((s) => s.refreshIntervalSec),
      (previous, next) => _startTimer(next),
    );

    final currentProvider = currentWeatherProvider(stationId);
    ref.listen<AsyncValue<CurrentWeather>>(currentProvider, (previous, next) {
      next.whenData((weather) {
        unawaited(_processAlerts(weather));
      });
    });

    final currentAsync = ref.watch(currentProvider);
    final hourlyAsync = ref.watch(
      hourlyForecastProvider((stationId: stationId, hours: 24)),
    );
    final dailyAsync = ref.watch(
      dailyForecastProvider((stationId: stationId, days: 7)),
    );
    final pressureDelta3h =
        ref.watch(pressureDelta3hProvider(stationId)).valueOrNull ?? 0.0;
    final weather = currentAsync.valueOrNull;
    final unread = ref.watch(
      alertControllerProvider.select((state) => state.unreadCount),
    );
    final condition = weather?.condition ?? WeatherCondition.cloudy;
    final isNight = condition.isNight;

    return Scaffold(
      body: WeatherBackground(
        condition: condition,
        isNight: isNight,
        child: SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: _onRefresh,
            edgeOffset: 8,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(
                bottom: AppSpacing.bottomNavClearance,
              ),
              children: [
                EntranceAnimation(
                  delay: const Duration(milliseconds: 40),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: _DashboardHeader(
                      weather: weather,
                      unread: unread,
                      refreshing: _refreshing,
                      nowTick: _nowTick,
                      isMockMode: settings.useMockData,
                      refreshIntervalSec: settings.refreshIntervalSec,
                      onRefresh: _onRefresh,
                      onOpenStations: () => context.push('/station-picker'),
                      onOpenAlerts: () => context.push('/alerts'),
                    ),
                  ),
                ),
                if (currentAsync.hasError && weather == null)
                  SizedBox(
                    height: 420,
                    child: ErrorView(
                      message: friendlyErrorMessage(currentAsync.error!),
                      onRetry: _onRefresh,
                    ),
                  )
                else if (weather == null)
                  const _DashboardSkeleton()
                else
                  _buildContent(
                    context,
                    weather,
                    hourlyAsync,
                    dailyAsync,
                    settings,
                    pressureDelta3h,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    CurrentWeather weather,
    AsyncValue<HourlyForecastBundle> hourlyAsync,
    AsyncValue<DailyForecastBundle> dailyAsync,
    AppSettings settings,
    double pressureDelta3h,
  ) {
    final temperatureUnit = settings.temperatureUnit;
    final windUnit = settings.windUnit;
    final pressureUnit = settings.pressureUnit;
    final hours = hourlyAsync.valueOrNull?.hours ?? const <HourlyForecast>[];
    final days = dailyAsync.valueOrNull?.days ?? const <DailyForecast>[];
    final stormAssessment = MicroStormFusionEngine.evaluate(
      weather: weather,
      pressureDelta3h: pressureDelta3h,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!weather.isOnline)
          OfflineBanner(
            message: 'Stasiun offline. Data terakhir ditampilkan.',
            timestamp: weather.updatedAt,
            icon: Icons.sensors_off_rounded,
          ),
        EntranceAnimation(
          delay: const Duration(milliseconds: 110),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _WeatherHeroCard(
              weather: weather,
              temperatureUnit: temperatureUnit,
              windUnit: windUnit,
            ),
          ),
        ),
        const SizedBox(height: 16),
        EntranceAnimation(
          delay: const Duration(milliseconds: 150),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: MicroStormRadarCard(assessment: stormAssessment),
          ),
        ),
        const SizedBox(height: 22),
        EntranceAnimation(
          delay: const Duration(milliseconds: 180),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionHeader(
              title: 'Prakiraan per Jam',
              icon: Icons.schedule_rounded,
              actionLabel: '48 jam',
              onAction: () => context.go('/forecast'),
            ),
          ),
        ),
        EntranceAnimation(
          delay: const Duration(milliseconds: 220),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: hourlyAsync.when(
              data: (bundle) => GlassCard(
                padding: const EdgeInsets.all(12),
                blur: false,
                child: HourlyStrip(
                  hours: bundle.hours.take(24).toList(),
                  temperatureUnit: temperatureUnit,
                ),
              ),
              loading: () => const SkeletonBox(height: 156, borderRadius: 24),
              error: (error, _) => GlassCard(
                child: SizedBox(
                  height: 120,
                  child: Center(
                    child: Text(
                      friendlyErrorMessage(error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        EntranceAnimation(
          delay: const Duration(milliseconds: 270),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionHeader(
              title: 'Data Sensor',
              icon: Icons.sensors_rounded,
            ),
          ),
        ),
        EntranceAnimation(
          delay: const Duration(milliseconds: 310),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _SensorGrid(
              weather: weather,
              temperatureUnit: temperatureUnit,
              windUnit: windUnit,
              pressureUnit: pressureUnit,
              onOpenChart: _openChart,
            ),
          ),
        ),
        const SizedBox(height: 14),
        EntranceAnimation(
          delay: const Duration(milliseconds: 340),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _HardwareHealthCard(
              weather: weather,
              nowTick: _nowTick,
              isMockMode: settings.useMockData,
              refreshIntervalSec: settings.refreshIntervalSec,
            ),
          ),
        ),
        const SizedBox(height: 22),
        EntranceAnimation(
          delay: const Duration(milliseconds: 360),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: InsightCard(
              text: buildWeatherInsight(
                weather: weather,
                hours: hours,
                days: days,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        EntranceAnimation(
          delay: const Duration(milliseconds: 410),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SectionHeader(
              title: '3 Hari ke Depan',
              icon: Icons.event_rounded,
              actionLabel: 'Lihat 7 hari',
              onAction: () => context.go('/forecast'),
            ),
          ),
        ),
        EntranceAnimation(
          delay: const Duration(milliseconds: 450),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              blur: false,
              child: dailyAsync.when(
                data: (bundle) => Column(
                  children: [
                    for (var i = 0; i < bundle.days.take(3).length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      DailyForecastTile(
                        day: bundle.days[i],
                        temperatureUnit: temperatureUnit,
                        onTap: () => showDailyDetailSheet(
                          context,
                          bundle.days[i],
                          temperatureUnit,
                        ),
                      ),
                    ],
                  ],
                ),
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SkeletonBox(height: 48),
                      SizedBox(height: 12),
                      SkeletonBox(height: 48),
                      SizedBox(height: 12),
                      SkeletonBox(height: 48),
                    ],
                  ),
                ),
                error: (error, _) => Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(friendlyErrorMessage(error)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DashboardHeader extends StatelessWidget {
  const _DashboardHeader({
    required this.weather,
    required this.unread,
    required this.refreshing,
    required this.nowTick,
    required this.isMockMode,
    required this.refreshIntervalSec,
    required this.onRefresh,
    required this.onOpenStations,
    required this.onOpenAlerts,
  });

  final CurrentWeather? weather;
  final int unread;
  final bool refreshing;
  final DateTime nowTick;
  final bool isMockMode;
  final int refreshIntervalSec;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenStations;
  final VoidCallback onOpenAlerts;

  String _liveUpdatedLabel(DateTime updatedAt) {
    final diffSec = nowTick.difference(updatedAt).inSeconds;
    if (diffSec < 3) return 'Baru saja';
    if (diffSec < 60) return '$diffSec detik lalu';
    return relativeTime(updatedAt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      blur: true,
      radius: AppRadius.card,
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: onOpenStations,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_rounded,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            weather?.stationName ?? 'Memuat stasiun...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary(brightness),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: AppColors.textSecondary(brightness),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (weather != null)
                          StatusPill(online: weather!.isOnline, compact: true),
                        if (weather != null) const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (isMockMode
                                    ? AppColors.warning
                                    : AppColors.primary(brightness))
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            isMockMode
                                ? 'MOCK'
                                : 'LIVE ${refreshIntervalSec}d',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isMockMode
                                  ? AppColors.warning
                                  : AppColors.primary(brightness),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            weather != null
                                ? _liveUpdatedLabel(weather!.updatedAt)
                                : 'Mengambil data sensor...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary(brightness),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Peringatan',
            onPressed: onOpenAlerts,
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: refreshing ? null : onRefresh,
            icon: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: refreshing
                  ? const SizedBox(
                      key: ValueKey('loading'),
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, key: ValueKey('idle')),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeatherHeroCard extends StatelessWidget {
  const _WeatherHeroCard({
    required this.weather,
    required this.temperatureUnit,
    required this.windUnit,
  });

  final CurrentWeather weather;
  final TemperatureUnit temperatureUnit;
  final WindUnit windUnit;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final temperature = convertTemperature(
      weather.temperatureC,
      temperatureUnit,
    );
    final unitLetter = temperatureUnit == TemperatureUnit.celsius ? 'C' : 'F';
    final textShadow = const [
      Shadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 2)),
    ];

    return Container(
      decoration: BoxDecoration(
        gradient: WeatherGradients.hero(
          weather.condition,
          isNight: weather.condition.isNight,
        ),
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: brightness == Brightness.dark ? 0.35 : 0.14,
            ),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sheet),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -50,
              child: _GlowCircle(size: 180, opacity: 0.16),
            ),
            Positioned(
              left: -30,
              bottom: -70,
              child: _GlowCircle(size: 160, opacity: 0.10),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.black.withValues(alpha: 0.10),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.18),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              top: 12,
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Icon(
                  weatherIcon(weather.condition),
                  size: 44,
                  color: Colors.white,
                  semanticLabel: weather.condition.label,
                  shadows: textShadow,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 76),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          weather.condition.label,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            shadows: textShadow,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Terasa seperti ${formatTemperature(weather.feelsLikeC, temperatureUnit)}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AnimatedNumber(
                          value: temperature,
                          formatter: (value) => value.toStringAsFixed(0),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 78,
                            height: 0.95,
                            fontWeight: FontWeight.w200,
                            letterSpacing: -2,
                            shadows: textShadow,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 10, left: 2),
                          child: Text(
                            '°$unitLetter',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _HeroChip(
                        icon: Icons.arrow_downward_rounded,
                        label:
                            'Min ${formatTemperature(weather.todayMinC, temperatureUnit)}',
                      ),
                      _HeroChip(
                        icon: Icons.arrow_upward_rounded,
                        label:
                            'Maks ${formatTemperature(weather.todayMaxC, temperatureUnit)}',
                      ),
                      _HeroChip(
                        icon: Icons.water_drop_outlined,
                        label: formatPercent(weather.humidityPct),
                      ),
                      _HeroChip(
                        icon: Icons.air_rounded,
                        label: formatWind(weather.windSpeedMs, windUnit),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: AppTypography.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _SensorGrid extends StatelessWidget {
  const _SensorGrid({
    required this.weather,
    required this.temperatureUnit,
    required this.windUnit,
    required this.pressureUnit,
    required this.onOpenChart,
  });

  final CurrentWeather weather;
  final TemperatureUnit temperatureUnit;
  final WindUnit windUnit;
  final PressureUnit pressureUnit;
  final ValueChanged<SensorParameter> onOpenChart;

  String _tempStatus(double c) {
    if (c < 23) return 'Sejuk';
    if (c < 29) return 'Nyaman';
    if (c < 33) return 'Hangat';
    return 'Panas';
  }

  String _humidityStatus(double pct) {
    if (pct < 45) return 'Kering';
    if (pct <= 75) return 'Ideal';
    return 'Lembap tinggi';
  }

  String _windBeaufort(double ms) {
    if (ms < 0.5) return 'Tenang (Bft 0)';
    if (ms < 3.3) return 'Sepoi ringan';
    if (ms < 7.9) return 'Angin sedang';
    return 'Angin kencang';
  }

  String _pressureStatus(double hpa) {
    if (hpa <= 0) return 'Belum terbaca';
    if (hpa < 1005) return 'Rendah • Potensi hujan';
    if (hpa <= 1015) return 'Normal';
    return 'Tinggi • Cerah stabil';
  }

  String _lightStatus(double lux) {
    if (lux < 100) return 'Gelap / Malam';
    if (lux < 8000) return 'Redup / Mendung';
    if (lux < 35000) return 'Terang';
    return 'Cahaya terik';
  }

  String _rainStatus(bool detected, double pct) {
    if (!detected && pct < 15) return 'Sensor kering';
    if (pct < 40) return 'Gerimis ringan';
    if (pct < 70) return 'Hujan sedang';
    return 'Hujan lebat';
  }

  @override
  Widget build(BuildContext context) {
    final lightValue = weather.lightLux >= 1000
        ? (weather.lightLux / 1000).toStringAsFixed(1)
        : weather.lightLux.toStringAsFixed(0);
    final lightUnit = weather.lightLux >= 1000 ? 'k lux' : 'lux';

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.24,
      children: [
        SensorMetricCard(
          icon: Icons.thermostat_rounded,
          label: 'Suhu',
          value: convertTemperature(
            weather.temperatureC,
            temperatureUnit,
          ).toStringAsFixed(1),
          unit: temperatureUnit.symbol,
          accent: parameterColor(SensorParameter.temperature),
          progress: ((weather.temperatureC - 15) / 28).clamp(0.0, 1.0),
          statusLabel: _tempStatus(weather.temperatureC),
          onTap: () => onOpenChart(SensorParameter.temperature),
        ),
        SensorMetricCard(
          icon: Icons.water_drop_rounded,
          label: 'Kelembapan',
          value: weather.humidityPct.toStringAsFixed(0),
          unit: '%',
          accent: parameterColor(SensorParameter.humidity),
          progress: (weather.humidityPct / 100).clamp(0.0, 1.0),
          statusLabel: _humidityStatus(weather.humidityPct),
          onTap: () => onOpenChart(SensorParameter.humidity),
        ),
        SensorMetricCard(
          icon: Icons.air_rounded,
          label: 'Kecepatan Angin',
          value: convertWind(weather.windSpeedMs, windUnit).toStringAsFixed(1),
          unit: windUnit.symbol,
          accent: parameterColor(SensorParameter.wind),
          progress: (weather.windSpeedMs / 15).clamp(0.0, 1.0),
          statusLabel: _windBeaufort(weather.windSpeedMs),
          onTap: () => onOpenChart(SensorParameter.wind),
        ),
        SensorMetricCard(
          icon: Icons.speed_rounded,
          label: 'Tekanan Udara',
          value: convertPressure(
            weather.pressureHpa,
            pressureUnit,
          ).toStringAsFixed(0),
          unit: pressureUnit.symbol,
          accent: parameterColor(SensorParameter.pressure),
          progress: ((weather.pressureHpa - 990) / 35).clamp(0.0, 1.0),
          statusLabel: _pressureStatus(weather.pressureHpa),
          onTap: () => onOpenChart(SensorParameter.pressure),
        ),
        SensorMetricCard(
          icon: Icons.light_mode_rounded,
          label: 'Intensitas Cahaya',
          value: lightValue,
          unit: lightUnit,
          accent: parameterColor(SensorParameter.light),
          progress: (weather.lightLux / 80000).clamp(0.0, 1.0),
          statusLabel: _lightStatus(weather.lightLux),
          onTap: () => onOpenChart(SensorParameter.light),
        ),
        SensorMetricCard(
          icon: Icons.umbrella_rounded,
          label: 'Status Hujan',
          value: weather.rainDetected ? 'Hujan' : 'Tidak',
          unit: weather.rainDetected
              ? '${weather.rainIntensityPct.toStringAsFixed(0)}%'
              : 'kering',
          accent: parameterColor(SensorParameter.rain),
          progress: (weather.rainIntensityPct / 100).clamp(0.0, 1.0),
          statusLabel: _rainStatus(
            weather.rainDetected,
            weather.rainIntensityPct,
          ),
          onTap: () => onOpenChart(SensorParameter.rain),
        ),
      ],
    );
  }
}

class _HardwareHealthCard extends StatelessWidget {
  const _HardwareHealthCard({
    required this.weather,
    required this.nowTick,
    required this.isMockMode,
    required this.refreshIntervalSec,
  });

  final CurrentWeather weather;
  final DateTime nowTick;
  final bool isMockMode;
  final int refreshIntervalSec;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final ageSec = nowTick.difference(weather.updatedAt).inSeconds.clamp(0, 99999);
    final ageText = ageSec < 60
        ? '${ageSec}d lalu'
        : relativeTime(weather.updatedAt);

    final sensors = [
      (
        'DHT22',
        weather.temperatureC > 0 && weather.humidityPct > 0,
        '${weather.temperatureC.toStringAsFixed(1)}° / ${weather.humidityPct.toStringAsFixed(0)}%',
      ),
      (
        'BMP180',
        weather.pressureHpa > 800,
        weather.pressureHpa > 800
            ? '${weather.pressureHpa.toStringAsFixed(0)} hPa'
            : 'Cek I2C',
      ),
      (
        'Anemometer',
        weather.windSpeedMs >= 0,
        '${weather.windSpeedMs.toStringAsFixed(1)} m/s',
      ),
      (
        'LDR',
        weather.lightLux >= 0,
        weather.lightLux >= 1000
            ? '${(weather.lightLux / 1000).toStringAsFixed(1)}k lux'
            : '${weather.lightLux.toStringAsFixed(0)} lux',
      ),
      (
        'Rain FC-37',
        true,
        weather.rainDetected
            ? 'Basah ${weather.rainIntensityPct.toStringAsFixed(0)}%'
            : 'Kering',
      ),
    ];

    final activeCount = sensors.where((s) => s.$2).length;

    return GlassCard(
      padding: const EdgeInsets.all(14),
      blur: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.memory_rounded,
                  size: 17,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kesehatan Hardware ESP32',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary(brightness),
                      ),
                    ),
                    Text(
                      isMockMode
                          ? 'Simulasi lokal • $activeCount/5 sensor aktif'
                          : 'ESP-NOW → Firebase • Sync tiap ${refreshIntervalSec}d • $ageText',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (activeCount == sensors.length
                          ? AppColors.successOf(brightness)
                          : AppColors.warning)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '$activeCount/5 OK',
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: activeCount == sensors.length
                        ? AppColors.successOf(brightness)
                        : AppColors.warning,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in sensors)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: (s.$2 ? AppColors.successOf(brightness) : AppColors.warning)
                        .withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: (s.$2 ? AppColors.successOf(brightness) : AppColors.warning)
                          .withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: s.$2 ? AppColors.successOf(brightness) : AppColors.warning,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '${s.$1} • ${s.$3}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          SkeletonBox(height: 230, borderRadius: 28),
          SizedBox(height: 20),
          SkeletonBox(height: 18, width: 160),
          SizedBox(height: 12),
          SkeletonBox(height: 156, borderRadius: 24),
          SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: SkeletonBox(height: 104, borderRadius: 18)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 104, borderRadius: 18)),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: SkeletonBox(height: 104, borderRadius: 18)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 104, borderRadius: 18)),
            ],
          ),
        ],
      ),
    );
  }
}
