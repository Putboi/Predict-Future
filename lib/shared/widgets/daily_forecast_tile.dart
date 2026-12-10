import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_gradients.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/weather_visuals.dart';
import '../models/enums.dart';
import '../models/forecasts.dart';
import 'pressable_scale.dart';

class DailyForecastTile extends StatelessWidget {
  const DailyForecastTile({
    super.key,
    required this.day,
    required this.temperatureUnit,
    this.onTap,
    this.minScale = 16,
    this.maxScale = 40,
    this.confidenceLabel,
  });

  final DailyForecast day;
  final TemperatureUnit temperatureUnit;
  final VoidCallback? onTap;
  final double minScale;
  final double maxScale;
  final String? confidenceLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final span = (maxScale - minScale).abs() < 0.1 ? 1.0 : maxScale - minScale;
    final start = ((day.tempMinC - minScale) / span).clamp(0.0, 1.0);
    final end = ((day.tempMaxC - minScale) / span).clamp(0.0, 1.0);
    final accent = conditionAccent(day.condition);

    return PressableScale(
      onTap: onTap,
      pressedScale: 0.98,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dayName(day.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary(brightness),
                    ),
                  ),
                  Text(
                    shortDate(day.date),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                weatherIconSmall(day.condition),
                color: accent,
                size: 19,
                semanticLabel: day.condition.label,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          day.condition.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.textSecondary(brightness),
                          ),
                        ),
                      ),
                      if (confidenceLabel != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: (confidenceLabel == 'Tinggi'
                                    ? AppColors.successOf(brightness)
                                    : AppColors.primary(brightness))
                                .withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            confidenceLabel!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: confidenceLabel == 'Tinggi'
                                  ? AppColors.successOf(brightness)
                                  : AppColors.primary(brightness),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Text(
                        formatTemperature(day.tempMinC, temperatureUnit),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppColors.textSecondary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final left = start * constraints.maxWidth;
                            final width = ((end - start) * constraints.maxWidth)
                                .clamp(4.0, constraints.maxWidth);
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: SizedBox(
                                height: 6,
                                child: Stack(
                                  children: [
                                    Container(
                                      color: theme
                                          .colorScheme
                                          .surfaceContainerHighest,
                                    ),
                                    Positioned(
                                      left: left,
                                      width: width,
                                      top: 0,
                                      bottom: 0,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient:
                                              WeatherGradients.temperatureRange(),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        formatTemperature(day.tempMaxC, temperatureUnit),
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                const Icon(
                  Icons.water_drop_rounded,
                  size: 12,
                  color: AppColors.accentHumidity,
                ),
                const SizedBox(height: 1),
                Text(
                  '${day.rainProbabilityPct.toStringAsFixed(0)}%',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary(brightness),
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
