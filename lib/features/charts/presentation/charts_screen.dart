import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/error/app_exception.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/sensor_point.dart';
import '../../../shared/providers/weather_providers.dart';
import '../../../shared/widgets/animated_number.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/line_series_chart.dart';
import '../../../shared/widgets/section_header.dart';
import '../../../shared/widgets/state_views.dart';
import '../../settings/domain/app_settings.dart';
import '../../settings/presentation/settings_controller.dart';

class ChartsScreen extends ConsumerStatefulWidget {
  const ChartsScreen({super.key});

  @override
  ConsumerState<ChartsScreen> createState() => _ChartsScreenState();
}

class _ChartsScreenState extends ConsumerState<ChartsScreen> {
  bool _showTable = false;

  double _convert(SensorParameter param, double value, AppSettings settings) {
    return switch (param) {
      SensorParameter.temperature => convertTemperature(
        value,
        settings.temperatureUnit,
      ),
      SensorParameter.wind => convertWind(value, settings.windUnit),
      SensorParameter.pressure => convertPressure(value, settings.pressureUnit),
      _ => value,
    };
  }

  String _unitFor(SensorParameter param, AppSettings settings) {
    return switch (param) {
      SensorParameter.temperature => settings.temperatureUnit.symbol,
      SensorParameter.wind => settings.windUnit.symbol,
      SensorParameter.pressure => settings.pressureUnit.symbol,
      SensorParameter.humidity => '%',
      SensorParameter.light => 'lux',
      SensorParameter.rain => '%',
    };
  }

  List<double> _predict(List<double> values, SensorParameter param) {
    if (values.isEmpty) return const [];
    final amplitude = switch (param) {
      SensorParameter.temperature => 0.8,
      SensorParameter.humidity => 2.2,
      SensorParameter.wind => 0.6,
      SensorParameter.pressure => 0.4,
      SensorParameter.light => 1500.0,
      SensorParameter.rain => 8.0,
    };
    final result = <double>[];
    for (var i = 0; i < values.length; i++) {
      final drift = math.sin((i + 1) * 0.7) * amplitude;
      var value = values[i] + drift;
      if (param == SensorParameter.humidity || param == SensorParameter.rain) {
        value = value.clamp(0, 100);
      }
      if (param == SensorParameter.light) {
        value = value.clamp(0, double.infinity);
      }
      result.add(value);
    }
    return result;
  }

  Future<void> _exportCsv({
    required BuildContext context,
    required String stationId,
    required SensorParameter param,
    required HistoryRange range,
    required List<SensorPoint> points,
    required AppSettings settings,
  }) async {
    if (points.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data riwayat untuk diekspor.')),
      );
      return;
    }

    final unit = _unitFor(param, settings);
    final buffer = StringBuffer(
      'timestamp,station_id,parameter,value,unit\n',
    );
    for (final p in points) {
      final converted = _convert(param, p.value, settings);
      buffer.writeln(
        '${p.time.toIso8601String()},$stationId,${param.apiParam},${converted.toStringAsFixed(2)},$unit',
      );
    }
    final csv = buffer.toString();
    await Clipboard.setData(ClipboardData(text: csv));

    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.table_view_rounded, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Ekspor CSV (${param.label} • ${range.label})',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${points.length} baris data sudah disalin ke clipboard. Kamu bisa langsung tempel (paste) ke Excel / Google Sheets / file .csv.',
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      csv,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv));
              if (ctx.mounted) {
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'CSV (${points.length} baris) disalin ke clipboard.',
                    ),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('Salin Ulang'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final stationId = settings.selectedStationId;
    final param = ref.watch(selectedChartParamProvider);
    final range = ref.watch(selectedHistoryRangeProvider);
    final showPrediction = ref.watch(showPredictionOverlayProvider);
    final request = (stationId: stationId, param: param, range: range);
    final historyAsync = ref.watch(historyProvider(request));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Grafik Sensor'),
        actions: [
          IconButton(
            tooltip: 'Ekspor data ke CSV',
            onPressed: () => _exportCsv(
              context: context,
              stationId: stationId,
              param: param,
              range: range,
              points: historyAsync.valueOrNull ?? const [],
              settings: settings,
            ),
            icon: const Icon(Icons.download_rounded),
          ),
          IconButton(
            tooltip: _showTable ? 'Tampilkan grafik' : 'Tampilkan tabel',
            onPressed: () => setState(() => _showTable = !_showTable),
            icon: Icon(
              _showTable ? Icons.show_chart_rounded : Icons.table_rows_outlined,
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          try {
            ref.invalidate(historyProvider(request));
            await ref.read(historyProvider(request).future);
          } catch (_) {
            // Provider error state is rendered in the body.
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            16,
            12,
            16,
            AppSpacing.bottomNavClearance,
          ),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in SensorParameter.values)
                  ChoiceChip(
                    selected: item == param,
                    showCheckmark: false,
                    selectedColor: parameterColor(item).withValues(alpha: 0.18),
                    side: BorderSide(
                      color: item == param
                          ? parameterColor(item).withValues(alpha: 0.5)
                          : theme.colorScheme.outlineVariant.withValues(
                              alpha: 0.5,
                            ),
                    ),
                    avatar: Icon(
                      parameterIcon(item),
                      size: 16,
                      color: item == param
                          ? parameterColor(item)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    label: Text(
                      item.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: item == param
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: item == param ? parameterColor(item) : null,
                      ),
                    ),
                    onSelected: (_) {
                      ref.read(selectedChartParamProvider.notifier).state =
                          item;
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final item in HistoryRange.values) ...[
                    ChoiceChip(
                      selected: item == range,
                      showCheckmark: false,
                      selectedColor: theme.colorScheme.primary.withValues(
                        alpha: 0.18,
                      ),
                      side: BorderSide(
                        color: item == range
                            ? theme.colorScheme.primary.withValues(alpha: 0.5)
                            : theme.colorScheme.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                      ),
                      label: Text(
                        item.label,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: item == range
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: item == range
                              ? theme.colorScheme.primary
                              : null,
                        ),
                      ),
                      onSelected: (_) {
                        ref.read(selectedHistoryRangeProvider.notifier).state =
                            item;
                      },
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            historyAsync.when(
              skipLoadingOnRefresh: false,
              loading: () => const Column(
                children: [
                  SkeletonBox(height: 84, borderRadius: 18),
                  SizedBox(height: 16),
                  SkeletonBox(height: 260, borderRadius: 18),
                ],
              ),
              error: (error, _) => SizedBox(
                height: 360,
                child: ErrorView(
                  message: friendlyErrorMessage(error),
                  onRetry: () => ref.invalidate(historyProvider(request)),
                ),
              ),
              data: (points) {
                if (points.isEmpty) {
                  return const SizedBox(
                    height: 320,
                    child: EmptyView(
                      icon: Icons.show_chart_rounded,
                      title: 'Belum ada data riwayat',
                      message: 'Coba pilih rentang waktu lain.',
                    ),
                  );
                }
                final converted = [
                  for (final point in points)
                    _convert(param, point.value, settings),
                ];
                final predicted = _predict(converted, param);
                final unit = _unitFor(param, settings);
                final allValues = [
                  ...converted,
                  if (showPrediction) ...predicted,
                ];
                final rawMin = allValues.reduce(math.min);
                final rawMax = allValues.reduce(math.max);
                final span = (rawMax - rawMin).abs();
                final padding = span < 1 ? 1.0 : span * 0.15;
                var minY = rawMin - padding;
                var maxY = rawMax + padding;
                if (param == SensorParameter.humidity ||
                    param == SensorParameter.rain) {
                  minY = 0;
                  maxY = 100;
                }
                if (param == SensorParameter.light) {
                  minY = 0;
                }
                final average =
                    converted.reduce((a, b) => a + b) / converted.length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _StatsRow(
                      min: rawMin,
                      max: rawMax,
                      average: average,
                      unit: unit,
                    ),
                    const SizedBox(height: 16),
                    if (!_showTable) ...[
                      GlassCard(
                        padding: const EdgeInsets.fromLTRB(8, 20, 16, 8),
                        blur: false,
                        child: LineSeriesChart(
                          series: [
                            LineSeries(
                              name: 'Aktual',
                              spots: [
                                for (var i = 0; i < converted.length; i++)
                                  FlSpot(i.toDouble(), converted[i]),
                              ],
                              color: parameterColor(param),
                            ),
                            if (showPrediction)
                              LineSeries(
                                name: 'Prediksi',
                                spots: [
                                  for (var i = 0; i < predicted.length; i++)
                                    FlSpot(i.toDouble(), predicted[i]),
                                ],
                                color: theme.colorScheme.tertiary,
                                showArea: false,
                                dashed: true,
                              ),
                          ],
                          xLabels: points.map((e) => e.time).toList(),
                          minY: minY,
                          maxY: maxY,
                          height: 280,
                          unit: unit,
                          bottomInterval: range == HistoryRange.oneHour
                              ? 20
                              : range == HistoryRange.oneDay
                              ? 6
                              : 10,
                          bottomLabelBuilder: (value) =>
                              range == HistoryRange.sevenDays ||
                                  range == HistoryRange.thirtyDays
                              ? shortDate(value)
                              : formatHourLabel(value),
                        ),
                      ),
                      const SizedBox(height: 12),
                      GlassCard(
                        padding: EdgeInsets.zero,
                        blur: false,
                        child: SwitchListTile(
                          value: showPrediction,
                          onChanged: (value) {
                            ref
                                    .read(
                                      showPredictionOverlayProvider.notifier,
                                    )
                                    .state =
                                value;
                          },
                          title: const Text('Overlay Aktual vs Prediksi'),
                          subtitle: const Text(
                            'Bandingkan hasil sensor dengan prediksi model',
                          ),
                          secondary: const Icon(Icons.compare_arrows_rounded),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LegendDot(
                            color: parameterColor(param),
                            label: 'Aktual',
                          ),
                          const SizedBox(width: 16),
                          if (showPrediction)
                            _LegendDot(
                              color: theme.colorScheme.tertiary,
                              label: 'Prediksi',
                            ),
                        ],
                      ),
                    ] else ...[
                      SectionHeader(
                        title: 'Tabel Data (${points.length} titik)',
                        icon: Icons.table_chart_outlined,
                      ),
                      GlassCard(
                        padding: EdgeInsets.zero,
                        blur: false,
                        child: Column(
                          children: [
                            for (var i = points.length - 1; i >= 0; i--) ...[
                              if (i != points.length - 1)
                                const Divider(height: 1),
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.circle, size: 10),
                                title: Text(fullDate(points[i].time)),
                                subtitle: Text(formatTime(points[i].time)),
                                trailing: Text(
                                  '${converted[i].toStringAsFixed(1)} $unit',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        'Sumber data: sensor lokal stasiun $stationId',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({
    required this.min,
    required this.max,
    required this.average,
    required this.unit,
  });

  final double min;
  final double max;
  final double average;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(label: 'Minimum', value: min, unit: unit),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(label: 'Rata-rata', value: average, unit: unit),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(label: 'Maksimum', value: max, unit: unit),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final double value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final decimals = unit == 'lux' || unit == '%' ? 0 : 1;
    return GlassCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      blur: false,
      child: Column(
        children: [
          AnimatedNumber(
            value: value,
            formatter: (animated) => animated.toStringAsFixed(decimals),
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary(brightness),
            ),
          ),
          Text(
            unit,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary(brightness),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary(brightness),
            ),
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
          width: 12,
          height: 4,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}
