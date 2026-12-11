import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_typography.dart';
import '../ml/weather_ml_predictor.dart';
import 'glass_card.dart';

/// Kartu Explainable AI (XAI) yang memvisualisasikan kontribusi setiap sensor
/// ESP32 terhadap probabilitas hujan yang diprediksi model GBDT on-device.
class ExplainableAiCard extends StatelessWidget {
  const ExplainableAiCard({
    super.key,
    required this.explanation,
    this.selectedHorizon = 1,
    this.onHorizonChanged,
  });

  final MlPredictionExplanation explanation;
  final int selectedHorizon;
  final ValueChanged<int>? onHorizonChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final maxAbs = explanation.attributions
        .map((a) => a.rainDeltaPct.abs())
        .fold<double>(10.0, (a, b) => b > a ? b : a);
    final diff = explanation.predictedRainProbPct - explanation.baseRainProbPct;
    final positiveColor = AppColors.accentRain;
    final negativeColor = AppColors.successOf(brightness);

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
                  Icons.auto_graph_rounded,
                  size: 19,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Explainable AI (XAI)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            'GBDT',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      'Alasan matematis di balik prediksi peluang hujan',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary(brightness),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (onHorizonChanged != null) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final day in const [1, 2, 3, 5, 7]) ...[
                    ChoiceChip(
                      label: Text(day == 1 ? 'Besok (H+1)' : 'H+$day'),
                      selected: selectedHorizon == day,
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => onHorizonChanged!(day),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          // Baseline -> Prediksi Final summary strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.55,
              ),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Row(
              children: [
                _SummaryStat(
                  label: 'Baseline',
                  value: '${explanation.baseRainProbPct.toStringAsFixed(0)}%',
                  color: AppColors.textSecondary(brightness),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward_rounded, size: 16),
                ),
                _SummaryStat(
                  label: 'Prediksi H+${explanation.horizonDay}',
                  value:
                      '${explanation.predictedRainProbPct.toStringAsFixed(0)}%',
                  color: diff >= 0 ? positiveColor : negativeColor,
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: (diff >= 0 ? positiveColor : negativeColor)
                        .withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: diff >= 0 ? positiveColor : negativeColor,
                      fontFeatures: AppTypography.tabular,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Legend
          Row(
            children: [
              _MiniLegend(color: positiveColor, text: 'Mendorong hujan (+)'),
              const SizedBox(width: 14),
              _MiniLegend(color: negativeColor, text: 'Mendorong cerah (−)'),
            ],
          ),
          const SizedBox(height: 10),
          // Diverging Attribution Bars (Top 5 most influential factors)
          for (final attr in explanation.attributions.take(5)) ...[
            _AttributionRow(
              attr: attr,
              maxAbs: maxAbs,
              positiveColor: positiveColor,
              negativeColor: negativeColor,
            ),
            const SizedBox(height: 9),
          ],
          const Divider(height: 12),
          Text(
            explanation.summary,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary(brightness),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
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
    return Column(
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
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: color,
            fontFeatures: AppTypography.tabular,
          ),
        ),
      ],
    );
  }
}

class _MiniLegend extends StatelessWidget {
  const _MiniLegend({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _AttributionRow extends StatelessWidget {
  const _AttributionRow({
    required this.attr,
    required this.maxAbs,
    required this.positiveColor,
    required this.negativeColor,
  });

  final FeatureAttribution attr;
  final double maxAbs;
  final Color positiveColor;
  final Color negativeColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final isPos = attr.rainDeltaPct >= 0;
    final barColor = isPos ? positiveColor : negativeColor;
    final fraction = (attr.rainDeltaPct.abs() / maxAbs).clamp(0.05, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${attr.factorName} • ${attr.sensorLabel} (${attr.readingText})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary(brightness),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isPos ? '+' : ''}${attr.rainDeltaPct.toStringAsFixed(1)}%',
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: barColor,
                fontFeatures: AppTypography.tabular,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // Diverging center-zero bar
        SizedBox(
          height: 7,
          child: Row(
            children: [
              // Left side (negative = pushes clear)
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: isPos ? 0.0 : fraction,
                    child: Container(
                      decoration: BoxDecoration(
                        color: negativeColor,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(99),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 1.5,
                color: AppColors.textSecondary(brightness)
                    .withValues(alpha: 0.45),
              ),
              // Right side (positive = pushes rain)
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: isPos ? fraction : 0.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: positiveColor,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(99),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
