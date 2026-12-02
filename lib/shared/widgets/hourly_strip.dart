import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/weather_visuals.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';

class HourlyStrip extends StatelessWidget {
  const HourlyStrip({
    super.key,
    required this.hours,
    required this.temperatureUnit,
  });

  final List<HourlyForecast> hours;
  final TemperatureUnit temperatureUnit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        itemCount: hours.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final hour = hours[index];
          final isNow = index == 0;
          final accent = conditionAccent(hour.condition);
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 68,
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
            decoration: BoxDecoration(
              gradient: isNow
                  ? LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        theme.colorScheme.primary.withValues(alpha: 0.24),
                        theme.colorScheme.primary.withValues(alpha: 0.10),
                      ],
                    )
                  : null,
              color: isNow
                  ? null
                  : theme.colorScheme.surface.withValues(
                      alpha: brightness == Brightness.dark ? 0.55 : 0.78,
                    ),
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(
                color: isNow
                    ? theme.colorScheme.primary.withValues(alpha: 0.4)
                    : brightness == Brightness.dark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.white.withValues(alpha: 0.8),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isNow ? 'Kini' : formatHourLabel(hour.time),
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: isNow ? FontWeight.w700 : FontWeight.w600,
                    color: isNow
                        ? theme.colorScheme.primary
                        : AppColors.textSecondary(brightness),
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    weatherIconSmall(hour.condition),
                    color: accent,
                    size: 20,
                    semanticLabel: hour.condition.label,
                  ),
                ),
                Text(
                  formatTemperature(hour.temperatureC, temperatureUnit),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.water_drop_rounded,
                      size: 11,
                      color: AppColors.accentHumidity,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${hour.rainProbabilityPct.toStringAsFixed(0)}%',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
