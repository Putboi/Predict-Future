import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_radius.dart';
import '../../app/theme/app_typography.dart';
import '../ml/micro_storm_fusion.dart';
import 'glass_card.dart';
import 'pressable_scale.dart';

Color _riskColor(StormRiskLevel level, Brightness brightness) {
  return switch (level) {
    StormRiskLevel.safe => AppColors.successOf(brightness),
    StormRiskLevel.watch => AppColors.warningOf(brightness),
    StormRiskLevel.warning => const Color(0xFFF97316),
    StormRiskLevel.severe => AppColors.dangerOf(brightness),
  };
}

/// Kartu interaktif Micro-Storm Fusion Radar pada Dashboard.
/// Menampilkan sonar radar berputar 60fps + skor risiko badai mikro (0–100)
/// hasil fusi 5 sensor fisik ESP32.
class MicroStormRadarCard extends StatefulWidget {
  const MicroStormRadarCard({
    super.key,
    required this.assessment,
  });

  final MicroStormAssessment assessment;

  @override
  State<MicroStormRadarCard> createState() => _MicroStormRadarCardState();
}

class _MicroStormRadarCardState extends State<MicroStormRadarCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweepController;

  @override
  void initState() {
    super.initState();
    _sweepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _sweepController.stop();
    } else if (!_sweepController.isAnimating) {
      _sweepController.repeat();
    }
  }

  @override
  void dispose() {
    _sweepController.dispose();
    super.dispose();
  }

  void _openDetails(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _MicroStormDetailSheet(assessment: widget.assessment),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final a = widget.assessment;
    final accent = _riskColor(a.level, brightness);

    return PressableScale(
      onTap: () => _openDetails(context),
      pressedScale: 0.985,
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        blur: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Radar Sonar Animated CustomPaint
                SizedBox(
                  width: 96,
                  height: 96,
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: _sweepController,
                      builder: (context, _) => CustomPaint(
                        painter: _SonarRadarPainter(
                          sweepAngle: _sweepController.value * 2 * math.pi,
                          accent: accent,
                          signals: a.signals,
                          isDark: brightness == Brightness.dark,
                        ),
                        child: Center(
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: accent.withValues(alpha: 0.16),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.65),
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '${a.riskScore}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: accent,
                                fontFeatures: AppTypography.tabular,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(
                                AppRadius.pill,
                              ),
                              border: Border.all(
                                color: accent.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.radar_rounded,
                                  size: 12,
                                  color: accent,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'FUSION RADAR',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: accent,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.textSecondary(brightness),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        a.level.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary(brightness),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        a.etaText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${a.signals.where((s) => s.reading != 'N/A').length}/5 sensor aktif • ${a.activeTriggerCount} sinyal badai • ΔP 3j: ${a.pressureDelta3h >= 0 ? '+' : ''}${a.pressureDelta3h.toStringAsFixed(1)} hPa',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1),
            const SizedBox(height: 8),
            // Mini indicator strip untuk 5 sensor fusi (tampilkan status aktif + level anomali)
            Row(
              children: [
                for (final s in a.signals)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final isOnline = s.reading != 'N/A';
                        final okColor = AppColors.successOf(brightness);
                        final dotColor = !isOnline
                            ? AppColors.textSecondary(
                                brightness,
                              ).withValues(alpha: 0.45)
                            : (s.triggered ? accent : okColor);
                        return Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: dotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    s.sensorName == 'Anemometer'
                                        ? 'Angin'
                                        : (s.sensorName == 'Rain FC-37'
                                              ? 'Hujan'
                                              : s.sensorName),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontSize: 10,
                                      fontWeight: s.triggered
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: s.triggered
                                          ? accent
                                          : AppColors.textPrimary(
                                              brightness,
                                            ).withValues(alpha: 0.85),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: !isOnline
                                      ? 0.0
                                      : (s.triggered
                                            ? s.ratio.clamp(0.25, 1.0)
                                            : 0.18),
                                  minHeight: 4,
                                  backgroundColor: dotColor.withValues(
                                    alpha: 0.16,
                                  ),
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    dotColor.withValues(
                                      alpha: s.triggered ? 1.0 : 0.65,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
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

class _SonarRadarPainter extends CustomPainter {
  const _SonarRadarPainter({
    required this.sweepAngle,
    required this.accent,
    required this.signals,
    required this.isDark,
  });

  final double sweepAngle;
  final Color accent;
  final List<SensorFusionSignal> signals;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 2;

    // Radar background disc
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = accent.withValues(alpha: isDark ? 0.10 : 0.07)
        ..style = PaintingStyle.fill,
    );

    // Concentric rings
    final ringPaint = Paint()
      ..color = accent.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (final factor in [0.42, 0.72, 1.0]) {
      canvas.drawCircle(center, radius * factor, ringPaint);
    }

    // Crosshairs
    final crossPaint = Paint()
      ..color = accent.withValues(alpha: 0.16)
      ..strokeWidth = 0.8;
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      crossPaint,
    );

    // Rotating sonar sweep sector
    final sweepShader = SweepGradient(
      startAngle: 0,
      endAngle: math.pi * 0.65,
      colors: [
        accent.withValues(alpha: 0.0),
        accent.withValues(alpha: 0.36),
      ],
      transform: GradientRotation(sweepAngle - math.pi * 0.65),
    ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = sweepShader
        ..style = PaintingStyle.fill,
    );

    // Sweep leading line
    final beamEnd = Offset(
      center.dx + math.cos(sweepAngle) * radius,
      center.dy + math.sin(sweepAngle) * radius,
    );
    canvas.drawLine(
      center,
      beamEnd,
      Paint()
        ..color = accent.withValues(alpha: 0.85)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // 5 Sensor blip dots arranged symmetrically around outer ring
    for (var i = 0; i < signals.length; i++) {
      final s = signals[i];
      final angle = -math.pi / 2 + (i * 2 * math.pi / signals.length);
      final dist = radius * (s.triggered ? 0.68 : 0.84);
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      if (s.triggered) {
        canvas.drawCircle(
          pos,
          6.5,
          Paint()..color = accent.withValues(alpha: 0.28),
        );
      }
      canvas.drawCircle(
        pos,
        s.triggered ? 3.4 : 2.2,
        Paint()
          ..color = s.triggered ? accent : accent.withValues(alpha: 0.38),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SonarRadarPainter oldDelegate) {
    return oldDelegate.sweepAngle != sweepAngle ||
        oldDelegate.accent != accent ||
        oldDelegate.signals != signals;
  }
}

class _MicroStormDetailSheet extends StatelessWidget {
  const _MicroStormDetailSheet({required this.assessment});

  final MicroStormAssessment assessment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final accent = _riskColor(assessment.level, brightness);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(Icons.radar_rounded, color: accent, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Micro-Storm Fusion Radar',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Skor Risiko ${assessment.riskScore}/100 • ${assessment.level.label}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: accent.withValues(alpha: 0.28)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  assessment.etaText,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  assessment.summary,
                  style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Rincian Fusi 5 Sensor ESP32',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          for (final s in assessment.signals) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: s.triggered
                              ? accent
                              : AppColors.textSecondary(brightness)
                                  .withValues(alpha: 0.35),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        s.sensorName,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '(${s.reading})',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '+${s.contributionPts.toStringAsFixed(0)} / ${s.maxPts.toStringAsFixed(0)} pt',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: s.triggered
                              ? accent
                              : AppColors.textSecondary(brightness),
                          fontFeatures: AppTypography.tabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: s.ratio.clamp(0.03, 1.0),
                      minHeight: 6,
                      backgroundColor: accent.withValues(alpha: 0.12),
                      valueColor: AlwaysStoppedAnimation<Color>(
                        s.triggered
                            ? accent
                            : AppColors.textSecondary(brightness)
                                .withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    s.detail,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: AppColors.textSecondary(brightness),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
