import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/forecasts.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/daily_forecast_tile.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/line_series_chart.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';
import 'daily_detail_sheet.dart';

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
    final isAdmin = ref.watch(
      authControllerProvider.select((state) => state.isAdmin),
    );
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prakiraan Cuaca'),
        actions: [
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
              settings: settings,
              onRefresh: () => _refresh(stationId),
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
    required this.settings,
    required this.onRefresh,
  });

  final AsyncValue<DailyForecastBundle> daysAsync;
  final AppSettings settings;
  final Future<void> Function() onRefresh;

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
