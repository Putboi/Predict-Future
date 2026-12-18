import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_radius.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/data/external_weather_reference_service.dart';
import '../../../shared/ml/weather_ml_predictor.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/forecasts.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/daily_forecast_tile.dart';
import '../../../shared/widgets/explainable_ai_card.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/line_series_chart.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import 'daily_detail_sheet.dart';
import 'ml_what_if_sheet.dart';

class ForecastScreen extends ConsumerStatefulWidget {
  const ForecastScreen({super.key});

  @override
  ConsumerState<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends ConsumerState<ForecastScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh(String stationId) async {
    try {
      final daily = dailyForecastProvider((stationId: stationId, days: 7));
      ref.invalidate(daily);
      await ref.read(daily.future);
      ref.invalidate(hourlyForecastProvider((stationId: stationId, hours: 48)));
      ref.invalidate(externalWeatherReferenceProvider);
    } catch (_) {
      // Provider error state is rendered in the body.
    }
  }

  Future<void> _pickDate(List<DailyForecast> days, TemperatureUnit unit) async {
    if (days.isEmpty) return;
    final selected = await showDatePicker(
      context: context,
      initialDate: days.first.date,
      firstDate: days.first.date,
      lastDate: days.last.date,
      helpText: 'Pilih tanggal prakiraan',
      cancelText: 'Batal',
      confirmText: 'Lihat',
    );
    if (selected == null || !mounted) return;
    final match = days.firstWhere(
      (day) =>
          day.date.year == selected.year &&
          day.date.month == selected.month &&
          day.date.day == selected.day,
      orElse: () => days.first,
    );
    await showDailyDetailSheet(context, match, unit);
  }

  Future<void> _retrain(String stationId) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const AlertDialog(
        content: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
            SizedBox(width: 16),
            Expanded(child: Text('Melatih ulang model...')),
          ],
        ),
      ),
    );
    try {
      await ref.read(weatherRepositoryProvider).retrainModel();
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ref.invalidate(dailyForecastProvider((stationId: stationId, days: 7)));
      ref.invalidate(hourlyForecastProvider((stationId: stationId, hours: 48)));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Model berhasil diperbarui.')),
      );
    } catch (error) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(friendlyErrorMessage(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final stationId = settings.selectedStationId;
    final dailyAsync = ref.watch(
      dailyForecastProvider((stationId: stationId, days: 7)),
    );
    final hourlyAsync = ref.watch(
      hourlyForecastProvider((stationId: stationId, hours: 48)),
    );
    final currentWeather = ref
        .watch(currentWeatherProvider(stationId))
        .valueOrNull;
    final modelInfoAsync = ref.watch(mlModelInfoProvider);
    final extRefAsync = ref.watch(externalWeatherReferenceProvider);
    final selectedXaiHorizon = ref.watch(selectedXaiHorizonProvider);
    final xaiAsync = ref.watch(
      mlExplanationProvider((
        stationId: stationId,
        horizonDay: selectedXaiHorizon,
      )),
    );
    final isAdmin = ref.watch(
      authControllerProvider.select((state) => state.isAdmin),
    );
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prakiraan Cuaca'),
        actions: [
          IconButton(
            tooltip: 'Lab Simulasi ML (What-If)',
            onPressed: () => showMlWhatIfSheet(
              context,
              initialWeather: currentWeather,
              temperatureUnit: settings.temperatureUnit,
            ),
            icon: const Icon(Icons.science_outlined),
          ),
          IconButton(
            tooltip: 'Pilih tanggal',
            onPressed: () => _pickDate(
              dailyAsync.valueOrNull?.days ?? const [],
              settings.temperatureUnit,
            ),
            icon: const Icon(Icons.event_outlined),
          ),
          if (isAdmin)
            IconButton(
              tooltip: 'Latih ulang model',
              onPressed: () => _retrain(stationId),
              icon: const Icon(Icons.model_training_outlined),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: '7 Hari'),
            Tab(text: 'Per Jam'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          RefreshIndicator(
            onRefresh: () => _refresh(stationId),
            child: _DailyTab(
              daysAsync: dailyAsync,
              modelInfoAsync: modelInfoAsync,
              extRefAsync: extRefAsync,
              xaiAsync: xaiAsync,
              selectedXaiHorizon: selectedXaiHorizon,
              onXaiHorizonChanged: (day) {
                ref.read(selectedXaiHorizonProvider.notifier).state = day;
              },
              settings: settings,
              onRefresh: () => _refresh(stationId),
              onOpenWhatIf: () => showMlWhatIfSheet(
                context,
                initialWeather: currentWeather,
                temperatureUnit: settings.temperatureUnit,
              ),
            ),
          ),
          RefreshIndicator(
            onRefresh: () => _refresh(stationId),
            child: _HourlyTab(
              hoursAsync: hourlyAsync,
              temperatureUnit: settings.temperatureUnit,
              onRefresh: () => _refresh(stationId),
            ),
          ),
        ],
      ),
      backgroundColor: theme.scaffoldBackgroundColor,
    );
  }
}

class _DailyTab extends StatelessWidget {
  const _DailyTab({
    required this.daysAsync,
    required this.modelInfoAsync,
    required this.extRefAsync,
    required this.xaiAsync,
    required this.selectedXaiHorizon,
    required this.onXaiHorizonChanged,
    required this.settings,
    required this.onRefresh,
    required this.onOpenWhatIf,
  });

  final AsyncValue<DailyForecastBundle> daysAsync;
  final AsyncValue<MlModelInfo> modelInfoAsync;
  final AsyncValue<ExternalWeatherReference> extRefAsync;
  final AsyncValue<MlPredictionExplanation?> xaiAsync;
  final int selectedXaiHorizon;
  final ValueChanged<int> onXaiHorizonChanged;
  final AppSettings settings;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenWhatIf;

  @override
  Widget build(BuildContext context) {
    return daysAsync.when(
      skipLoadingOnRefresh: false,
      loading: () => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          AppSpacing.bottomNavClearance,
        ),
        children: const [
          SkeletonBox(height: 56),
          SizedBox(height: 12),
          SkeletonBox(height: 56),
          SizedBox(height: 12),
          SkeletonBox(height: 56),
          SizedBox(height: 12),
          SkeletonBox(height: 56),
          SizedBox(height: 12),
          SkeletonBox(height: 56),
        ],
      ),
      error: (error, _) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 420,
            child: ErrorView(
              message: friendlyErrorMessage(error),
              onRetry: onRefresh,
            ),
          ),
        ],
      ),
      data: (bundle) {
        final days = bundle.days;
        final minScale = days.isEmpty
            ? 16.0
            : days.map((d) => d.tempMinC).reduce(math.min) - 1;
        final maxScale = days.isEmpty
            ? 40.0
            : days.map((d) => d.tempMaxC).reduce(math.max) + 1;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            16,
            16,
            16,
            AppSpacing.bottomNavClearance,
          ),
          children: [
            if (days.isNotEmpty) ...[
              SectionHeader(
                title: 'Tren Suhu & Peluang Hujan 7 Hari',
                icon: Icons.insights_rounded,
                actionLabel: 'Simulasi ML',
                onAction: onOpenWhatIf,
              ),
              _SevenDayCombinedChart(
                days: days,
                temperatureUnit: settings.temperatureUnit,
              ),
              const SizedBox(height: 18),
            ],
            SectionHeader(
              title: 'Prakiraan 7 Hari',
              icon: Icons.calendar_month_rounded,
              actionLabel: 'Pilih tanggal',
              onAction: () async {
                final selected = await showDatePicker(
                  context: context,
                  initialDate: days.first.date,
                  firstDate: days.first.date,
                  lastDate: days.last.date,
                );
                if (selected == null || !context.mounted) return;
                final match = days.firstWhere(
                  (day) =>
                      day.date.year == selected.year &&
                      day.date.month == selected.month &&
                      day.date.day == selected.day,
                  orElse: () => days.first,
                );
                await showDailyDetailSheet(
                  context,
                  match,
                  settings.temperatureUnit,
                );
              },
            ),
            GlassCard(
              padding: EdgeInsets.zero,
              blur: false,
              child: Column(
                children: [
                  for (var i = 0; i < days.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    DailyForecastTile(
                      day: days[i],
                      temperatureUnit: settings.temperatureUnit,
                      minScale: minScale,
                      maxScale: maxScale,
                      confidenceLabel: i < 3 ? 'Tinggi' : 'Sedang',
                      onTap: () => showDailyDetailSheet(
                        context,
                        days[i],
                        settings.temperatureUnit,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            xaiAsync.when(
              data: (explanation) => explanation == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: ExplainableAiCard(
                        explanation: explanation,
                        selectedHorizon: selectedXaiHorizon,
                        onHorizonChanged: onXaiHorizonChanged,
                      ),
                    ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            modelInfoAsync.when(
              data: (info) => _MlModelMetricsCard(
                info: info,
                onOpenWhatIf: onOpenWhatIf,
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            extRefAsync.when(
              data: (extRef) => Padding(
                padding: const EdgeInsets.only(top: 16),
                child: _ExternalReferenceCard(
                  reference: extRef,
                  temperatureUnit: settings.temperatureUnit,
                ),
              ),
              loading: () => const SizedBox.shrink(),
              error: (_, _) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 16),
            _ModelFooter(
              source: bundle.source,
              modelVersion: bundle.modelVersion,
              generatedAt: bundle.generatedAt,
            ),
          ],
        );
      },
    );
  }
}

class _HourlyTab extends StatelessWidget {
  const _HourlyTab({
    required this.hoursAsync,
    required this.temperatureUnit,
    required this.onRefresh,
  });

  final AsyncValue<HourlyForecastBundle> hoursAsync;
  final TemperatureUnit temperatureUnit;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return hoursAsync.when(
      skipLoadingOnRefresh: false,
      loading: () => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          16,
          16,
          16,
          AppSpacing.bottomNavClearance,
        ),
        children: const [
          SkeletonBox(height: 240, borderRadius: 18),
          SizedBox(height: 16),
          SkeletonBox(height: 200, borderRadius: 18),
        ],
      ),
      error: (error, _) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: 420,
            child: ErrorView(
              message: friendlyErrorMessage(error),
              onRetry: onRefresh,
            ),
          ),
        ],
      ),
      data: (bundle) {
        final hours = bundle.hours;
        if (hours.isEmpty) {
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: const [
              SizedBox(
                height: 400,
                child: EmptyView(
                  icon: Icons.schedule_rounded,
                  title: 'Belum ada data prakiraan per jam',
                ),
              ),
            ],
          );
        }
        final times = hours.map((h) => h.time).toList();
        final temps = [
          for (var i = 0; i < hours.length; i++)
            FlSpot(i.toDouble(), hours[i].temperatureC),
        ];
        final rain = [
          for (var i = 0; i < hours.length; i++)
            FlSpot(i.toDouble(), hours[i].rainProbabilityPct),
        ];
        final tempMin = hours.map((h) => h.temperatureC).reduce(math.min) - 2;
        final tempMax = hours.map((h) => h.temperatureC).reduce(math.max) + 2;
        final theme = Theme.of(context);

        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            16,
            16,
            16,
            AppSpacing.bottomNavClearance,
          ),
          children: [
            SectionHeader(title: 'Suhu 48 Jam', icon: Icons.thermostat_rounded),
            GlassCard(
              padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
              blur: false,
              child: LineSeriesChart(
                series: [
                  LineSeries(
                    name: 'Suhu',
                    spots: temps,
                    color: parameterColor(SensorParameter.temperature),
                  ),
                ],
                xLabels: times,
                minY: tempMin,
                maxY: tempMax,
                unit: '°C',
                bottomInterval: 6,
              ),
            ),
            const SizedBox(height: 20),
            SectionHeader(
              title: 'Peluang Hujan 48 Jam',
              icon: Icons.umbrella_rounded,
            ),
            GlassCard(
              padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
              blur: false,
              child: LineSeriesChart(
                series: [
                  LineSeries(
                    name: 'Peluang hujan',
                    spots: rain,
                    color: theme.colorScheme.primary,
                  ),
                ],
                xLabels: times,
                minY: 0,
                maxY: 100,
                height: 190,
                unit: '%',
                bottomInterval: 6,
                leftLabelBuilder: (value) => '${value.toStringAsFixed(0)}%',
              ),
            ),
            const SizedBox(height: 20),
            SectionHeader(title: 'Ringkasan per Jam'),
            GlassCard(
              padding: EdgeInsets.zero,
              blur: false,
              child: Column(
                children: [
                  for (var i = 0; i < hours.length && i < 24; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      dense: true,
                      leading: Icon(
                        weatherIconSmall(hours[i].condition),
                        color: conditionAccent(hours[i].condition),
                      ),
                      title: Text(
                        '${dayName(hours[i].time)}, ${formatHourLabel(hours[i].time)}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(hours[i].condition.label),
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            formatTemperature(
                              hours[i].temperatureC,
                              temperatureUnit,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Hujan ${hours[i].rainProbabilityPct.toStringAsFixed(0)}%',
                            style: theme.textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            _ModelFooter(
              source: bundle.source,
              modelVersion: bundle.modelVersion,
              generatedAt: bundle.generatedAt,
            ),
          ],
        );
      },
    );
  }
}

class _SevenDayCombinedChart extends StatelessWidget {
  const _SevenDayCombinedChart({
    required this.days,
    required this.temperatureUnit,
  });

  final List<DailyForecast> days;
  final TemperatureUnit temperatureUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final maxSpots = [
      for (var i = 0; i < days.length; i++)
        FlSpot(
          i.toDouble(),
          convertTemperature(days[i].tempMaxC, temperatureUnit),
        ),
    ];
    final minSpots = [
      for (var i = 0; i < days.length; i++)
        FlSpot(
          i.toDouble(),
          convertTemperature(days[i].tempMinC, temperatureUnit),
        ),
    ];
    final allTemps = [
      ...maxSpots.map((s) => s.y),
      ...minSpots.map((s) => s.y),
    ];
    final minY = allTemps.reduce(math.min) - 2;
    final maxY = allTemps.reduce(math.max) + 2;

    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 16, 14, 14),
      blur: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _LegendDot(
                color: parameterColor(SensorParameter.temperature),
                label: 'Suhu Maks',
              ),
              const SizedBox(width: 14),
              _LegendDot(
                color: AppColors.primary(brightness),
                label: 'Suhu Min',
              ),
              const Spacer(),
              Text(
                temperatureUnit.symbol,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.textSecondary(brightness),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 155,
            child: LineChart(
              LineChartData(
                minY: minY,
                maxY: maxY,
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: ((maxY - minY) / 3).clamp(1, 20),
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: theme.colorScheme.outlineVariant.withValues(
                      alpha: 0.35,
                    ),
                    strokeWidth: 1,
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 34,
                      getTitlesWidget: (v, _) => Text(
                        '${v.toStringAsFixed(0)}°',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        final idx = v.round();
                        if (idx < 0 || idx >= days.length) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            dayName(days[idx].date).substring(0, 3),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.textSecondary(brightness),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: maxSpots,
                    isCurved: true,
                    color: parameterColor(SensorParameter.temperature),
                    barWidth: 2.6,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: parameterColor(
                        SensorParameter.temperature,
                      ).withValues(alpha: 0.10),
                    ),
                  ),
                  LineChartBarData(
                    spots: minSpots,
                    isCurved: true,
                    color: AppColors.primary(brightness),
                    barWidth: 2.2,
                    dashArray: [5, 4],
                    dotData: const FlDotData(show: true),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.water_drop_rounded,
                size: 14,
                color: AppColors.accentHumidity,
              ),
              const SizedBox(width: 5),
              Text(
                'Peluang Hujan Harian',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary(brightness),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final d in days)
                Expanded(
                  child: Column(
                    children: [
                      Text(
                        '${d.rainProbabilityPct.toStringAsFixed(0)}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accentHumidity,
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 14,
                        height: 36,
                        alignment: Alignment.bottomCenter,
                        decoration: BoxDecoration(
                          color: AppColors.accentHumidity.withValues(
                            alpha: 0.12,
                          ),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: FractionallySizedBox(
                          heightFactor: (d.rainProbabilityPct / 100).clamp(
                            0.08,
                            1.0,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: d.rainProbabilityPct >= 60
                                  ? AppColors.accentRain
                                  : AppColors.accentHumidity,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dayName(d.date).substring(0, 3),
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontSize: 10,
                          color: AppColors.textSecondary(brightness),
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

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _MlModelMetricsCard extends StatelessWidget {
  const _MlModelMetricsCard({
    required this.info,
    required this.onOpenWhatIf,
  });

  final MlModelInfo info;
  final VoidCallback onOpenWhatIf;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;

    return GlassCard(
      padding: const EdgeInsets.all(14),
      blur: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.psychology_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.algorithm,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${info.datasetLocation} • ${info.hourlyRows} baris (${info.datasetRange})',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _MetricChip(
                label: 'MAE Suhu',
                value: '${info.avgTempMae.toStringAsFixed(2)} °C',
                color: parameterColor(SensorParameter.temperature),
              ),
              _MetricChip(
                label: 'MAE Lembap',
                value: '${info.avgHumidityMae.toStringAsFixed(1)}%',
                color: parameterColor(SensorParameter.humidity),
              ),
              _MetricChip(
                label: 'MAE Tekanan',
                value: '${info.avgPressureMae.toStringAsFixed(2)} hPa',
                color: parameterColor(SensorParameter.pressure),
              ),
              _MetricChip(
                label: 'Akurasi Hujan',
                value: '${(info.avgRainAccuracy * 100).toStringAsFixed(1)}%',
                color: AppColors.successOf(brightness),
              ),
              _MetricChip(
                label: 'ROC-AUC',
                value: info.avgRainRocAuc.toStringAsFixed(3),
                color: AppColors.primary(brightness),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonalIcon(
              onPressed: onOpenWhatIf,
              icon: const Icon(Icons.science_rounded, size: 18),
              label: const Text('Uji Simulasi "What-If" Sensor'),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: AppColors.textSecondary(theme.brightness),
            ),
          ),
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
              fontFeatures: AppTypography.tabular,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExternalReferenceCard extends StatelessWidget {
  const _ExternalReferenceCard({
    required this.reference,
    required this.temperatureUnit,
  });

  final ExternalWeatherReference reference;
  final TemperatureUnit temperatureUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final cur = reference.currentSlot;
    final accentColor = switch (reference.activeSource) {
      ExternalWeatherSource.accuWeather => const Color(0xFFEA580C),
      ExternalWeatherSource.bmkgTembalang => AppColors.successOf(brightness),
      ExternalWeatherSource.openMeteoTembalang => AppColors.primary(brightness),
      ExternalWeatherSource.onDeviceOnly => AppColors.warningOf(brightness),
    };
    final iconData = switch (reference.activeSource) {
      ExternalWeatherSource.accuWeather => Icons.wb_sunny_rounded,
      ExternalWeatherSource.bmkgTembalang => Icons.verified_rounded,
      ExternalWeatherSource.openMeteoTembalang => Icons.public_rounded,
      ExternalWeatherSource.onDeviceOnly => Icons.memory_rounded,
    };

    return GlassCard(
      padding: const EdgeInsets.all(14),
      blur: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(iconData, size: 20, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reference.activeSource.title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      reference.locationLabel,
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
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  reference.activeSource.shortLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          if (reference.fallbackNotice != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color:
                    (reference.accuWeatherStatus.isQuotaExhausted
                            ? AppColors.warningOf(brightness)
                            : AppColors.primary(brightness))
                        .withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      (reference.accuWeatherStatus.isQuotaExhausted
                              ? AppColors.warningOf(brightness)
                              : AppColors.primary(brightness))
                          .withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    reference.accuWeatherStatus.isQuotaExhausted
                        ? Icons.swap_horiz_rounded
                        : Icons.shield_outlined,
                    size: 16,
                    color: reference.accuWeatherStatus.isQuotaExhausted
                        ? AppColors.warningOf(brightness)
                        : AppColors.primary(brightness),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      reference.fallbackNotice!,
                      style: theme.textTheme.labelSmall?.copyWith(
                        height: 1.38,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (cur != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _MetricChip(
                  label: 'Kondisi',
                  value: cur.weatherDesc,
                  color: AppColors.primary(brightness),
                ),
                _MetricChip(
                  label: 'Suhu',
                  value: formatTemperature(cur.tempC, temperatureUnit),
                  color: parameterColor(SensorParameter.temperature),
                ),
                _MetricChip(
                  label: 'Lembap',
                  value: '${cur.humidityPct.toStringAsFixed(0)}%',
                  color: parameterColor(SensorParameter.humidity),
                ),
                _MetricChip(
                  label: 'Angin',
                  value: cur.windDir == '-'
                      ? '${cur.windSpeedMs.toStringAsFixed(1)} m/s'
                      : '${cur.windSpeedMs.toStringAsFixed(1)} m/s (${cur.windDir})',
                  color: parameterColor(SensorParameter.wind),
                ),
                _MetricChip(
                  label: 'Awan',
                  value: '${cur.cloudCoverPct}%',
                  color: AppColors.textSecondary(brightness),
                ),
              ],
            ),
          ],
          if (reference.upcomingSlots.length > 1) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 68,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: reference.upcomingSlots.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final slot = reference.upcomingSlots[index];
                  return Container(
                    width: 108,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          formatHourLabel(slot.localDatetime),
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary(brightness),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${formatTemperature(slot.tempC, temperatureUnit)} • ${slot.humidityPct.toStringAsFixed(0)}%',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          slot.weatherDesc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 10,
                            color: AppColors.textSecondary(brightness),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            reference.sourceAttribution,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: AppColors.textSecondary(brightness),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModelFooter extends StatelessWidget {
  const _ModelFooter({
    required this.source,
    required this.modelVersion,
    required this.generatedAt,
  });

  final String source;
  final String modelVersion;
  final DateTime generatedAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sourceLabel = source == 'local_model'
        ? 'Model lokal'
        : 'Sumber eksternal';
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.verified_outlined,
          size: 14,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$sourceLabel • $modelVersion • dibuat ${relativeTime(generatedAt)}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}
