import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_shadows.dart';
import '../../app/theme/app_typography.dart';

enum InsightLevel { info, warning, danger }

/// Small summary card that surfaces an automatic recommendation.
class InsightCard extends StatelessWidget {
  const InsightCard({
    super.key,
    required this.text,
    this.title = 'Insight Cuaca',
    this.icon = Icons.auto_awesome_rounded,
    this.level = InsightLevel.info,
  });

  final String text;
  final String title;
  final IconData icon;
  final InsightLevel level;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final accent = switch (level) {
      InsightLevel.info => AppColors.primary(brightness),
      InsightLevel.warning => AppColors.warningOf(brightness),
      InsightLevel.danger => AppColors.dangerOf(brightness),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.card),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(
              alpha: brightness == Brightness.dark ? 0.24 : 0.16,
            ),
            accent.withValues(
              alpha: brightness == Brightness.dark ? 0.08 : 0.04,
            ),
          ],
        ),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
        boxShadow: AppShadows.soft(brightness),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textPrimary(brightness),
                    height: 1.45,
                    fontFeatures: AppTypography.tabular,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
