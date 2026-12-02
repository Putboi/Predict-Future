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
    final interval =
        bottomInterval ??
        (xLabels.length > 40
            ? 10
            : xLabels.length > 20
            ? 5
            : 3);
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
          maxX: (xLabels.length - 1).toDouble().clamp(1, double.infinity),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: (maxY - minY) / 4,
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
                reservedSize: 42,
                interval: (maxY - minY) / 4,
                getTitlesWidget: (value, meta) {
                  return Text(
                    leftLabelBuilder?.call(value) ?? value.toStringAsFixed(0),
                    style: labelStyle,
                    textAlign: TextAlign.right,
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                interval: interval.toDouble(),
                getTitlesWidget: (value, meta) {
                  final index = value.round();
                  if (index < 0 || index >= xLabels.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      bottomLabelBuilder?.call(xLabels[index]) ??
                          formatHourLabel(xLabels[index]),
                      style: labelStyle,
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
