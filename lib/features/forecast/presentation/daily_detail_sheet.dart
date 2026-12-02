import 'package:flutter/material.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/weather_visuals.dart';
import '../../../shared/models/enums.dart';
import '../../../shared/models/forecasts.dart';

Future<void> showDailyDetailSheet(
  BuildContext context,
  DailyForecast day,
  TemperatureUnit unit,
) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) {
      final theme = Theme.of(context);
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    weatherIcon(day.condition),
                    size: 40,
                    color: conditionAccent(day.condition),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullDate(day.date),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          day.condition.label,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Metric(
                    label: 'Min',
                    value: formatTemperature(day.tempMinC, unit),
                  ),
                  _Metric(
                    label: 'Rata-rata',
                    value: formatTemperature(day.tempAvgC, unit),
                  ),
                  _Metric(
                    label: 'Maks',
                    value: formatTemperature(day.tempMaxC, unit),
                  ),
                ],
              ),
              const Divider(height: 28),
              _DetailRow(
                icon: Icons.water_drop_outlined,
                label: 'Kelembapan',
                value: '${day.humidityPct.toStringAsFixed(0)}%',
              ),
              _DetailRow(
                icon: Icons.speed_rounded,
                label: 'Tekanan udara',
                value: '${day.pressureHpa.toStringAsFixed(0)} hPa',
              ),
              _DetailRow(
                icon: Icons.air_rounded,
                label: 'Kecepatan angin',
                value: '${day.windSpeedMs.toStringAsFixed(1)} m/s',
              ),
              _DetailRow(
                icon: Icons.umbrella_rounded,
                label: 'Peluang hujan',
                value: '${day.rainProbabilityPct.toStringAsFixed(0)}%',
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.tips_and_updates_outlined,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _summary(day),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _summary(DailyForecast day) {
  final rain = day.rainProbabilityPct;
  final temp = day.tempMaxC;
  if (rain >= 65) {
    return 'Peluang hujan tinggi. Bawa payung dan siapkan jas hujan untuk perjalanan.';
  }
  if (temp >= 33) {
    return 'Suhu maksimum cukup tinggi. Gunakan pelindung kepala dan cukupi cairan tubuh.';
  }
  if (rain >= 35) {
    return 'Berpotensi hujan ringan. Aktivitas luar ruangan masih memungkinkan.';
  }
  return 'Cuaca cenderung kering. Waktu yang baik untuk aktivitas di luar.';
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
