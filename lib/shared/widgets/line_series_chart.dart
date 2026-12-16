import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../app/theme/app_gradients.dart';
import '../../app/theme/app_typography.dart';
import '../../core/utils/formatters.dart';

class LineSeries {
  const LineSeries({
    required this.name,
    required this.spots,
    required this.color,
    this.showArea = true,
    this.dashed = false,
  });

  final String name;
  final List<FlSpot> spots;
  final Color color;
  final bool showArea;
  final bool dashed;
}

class LineSeriesChart extends StatelessWidget {
  const LineSeriesChart({
    super.key,
    required this.series,
    required this.xLabels,
    required this.minY,
    required this.maxY,
    this.height = 220,
    this.bottomInterval,
    this.leftLabelBuilder,
    this.bottomLabelBuilder,
    this.unit = '',
  });

  final List<LineSeries> series;
  final List<DateTime> xLabels;
  final double minY;
  final double maxY;
  final double height;
  final int? bottomInterval;
  final String Function(double value)? leftLabelBuilder;
  final String Function(DateTime value)? bottomLabelBuilder;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brightness = theme.brightness;
    final maxIdx = math.max(1, xLabels.length - 1);
    // Pastikan maksimal ~4-5 label di sumbu X agar tidak pernah saling menumpuk
    final autoInterval = math.max(1, (maxIdx / 4).ceil());
    final interval = bottomInterval != null
        ? math.max(bottomInterval!, autoInterval)
        : autoInterval;
    final ySpan = (maxY - minY).abs() < 0.001 ? 1.0 : (maxY - minY);
    final yInterval = ySpan / 4;
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
      fontSize: 10,
      fontFeatures: AppTypography.tabular,
    );
    final gridColor = theme.colorScheme.outlineVariant.withValues(
      alpha: brightness == Brightness.dark ? 0.22 : 0.45,
    );

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minY: minY,
          maxY: maxY,
          minX: 0,
          maxX: maxIdx.toDouble(),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (value) => FlLine(
              color: gridColor,
              strokeWidth: 1,
              dashArray: const [4, 4],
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
                reservedSize: 44,
                interval: yInterval,
                getTitlesWidget: (value, meta) {
                  // Hindari label ganda yang terlalu dekat tepi atas/bawah
                  if ((value - minY).abs() > 0.01 &&
                      (maxY - value).abs() < yInterval * 0.25 &&
                      (maxY - value).abs() > 0.01) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      leftLabelBuilder?.call(value) ?? value.toStringAsFixed(0),
                      style: labelStyle,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: interval.toDouble(),
                getTitlesWidget: (value, meta) {
                  if ((value - value.round()).abs() > 0.01) {
                    return const SizedBox.shrink();
                  }
                  final index = value.round();
                  if (index < 0 || index >= xLabels.length) {
                    return const SizedBox.shrink();
                  }
                  // Skip tick yang terlalu mepet dengan batas kanan agar tidak tabrakan
                  if (index != 0 &&
                      index != maxIdx &&
                      (maxIdx - index) < interval * 0.45) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    axisSide: meta.axisSide,
                    space: 6,
                    fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                    child: Text(
                      bottomLabelBuilder?.call(xLabels[index]) ??
                          formatHourLabel(xLabels[index]),
                      style: labelStyle,
                      maxLines: 1,
                      softWrap: false,
                    ),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (spot) => brightness == Brightness.dark
                  ? const Color(0xF21B263B)
                  : const Color(0xF20F172A),
              tooltipRoundedRadius: 12,
              tooltipPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 8,
              ),
              getTooltipItems: (spots) {
                return spots.map((spot) {
                  final seriesIndex = spot.barIndex;
                  final index = spot.x.round().clamp(0, xLabels.length - 1);
                  final name = seriesIndex < series.length
                      ? series[seriesIndex].name
                      : '';
                  return LineTooltipItem(
                    '$name\n${spot.y.toStringAsFixed(1)}$unit\n${formatTime(xLabels[index])}',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      height: 1.4,
                    ),
                  );
                }).toList();
              },
            ),
          ),
          lineBarsData: [
            for (final item in series)
              LineChartBarData(
                spots: item.spots,
                isCurved: true,
                curveSmoothness: 0.3,
                color: item.color,
                barWidth: 2.6,
                isStrokeCapRound: true,
                dashArray: item.dashed ? const [6, 4] : null,
                dotData: FlDotData(
                  show: true,
                  checkToShowDot: (spot, barData) => false,
                  getDotPainter: (spot, percent, barData, index) {
                    return FlDotCirclePainter(
                      radius: 4,
                      color: item.color,
                      strokeWidth: 2,
                      strokeColor: theme.colorScheme.surface,
                    );
                  },
                ),
                belowBarData: BarAreaData(
                  show: item.showArea,
                  gradient: WeatherGradients.sensorArea(item.color),
                ),
              ),
          ],
        ),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}
