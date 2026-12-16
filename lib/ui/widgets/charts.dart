import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../theme/app_theme.dart';

class ChartSeries {
  const ChartSeries(this.label, this.points, this.color, {this.dashed = false, this.fill = false});
  final String label;

  /// (x, y) pairs.
  final List<(double, double)> points;
  final Color color;
  final bool dashed;
  final bool fill;
}

/// Line chart used for points / rank progression.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.series,
    this.height = 200,
    this.invertY = false,
    this.xLabel = 'GW',
    this.compactY = false,
    this.labelColor,
    this.gridColor,
    this.showDots = false,
  });

  final List<ChartSeries> series;
  final double height;
  final Color? labelColor;
  final Color? gridColor;
  final bool showDots;

  /// For ranks: lower is better, so draw best at the top.
  final bool invertY;
  final String xLabel;
  final bool compactY;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final all = series.expand((s) => s.points).toList();
    if (all.isEmpty) return SizedBox(height: height);
    var minY = all.map((e) => e.$2).reduce(math.min);
    var maxY = all.map((e) => e.$2).reduce(math.max);
    if (minY == maxY) {
      minY -= 1;
      maxY += 1;
    }
    final pad = (maxY - minY) * 0.12;
    final minX = all.map((e) => e.$1).reduce(math.min);
    final maxX = all.map((e) => e.$1).reduce(math.max);
    double tr(double y) => invertY ? -y : y;
    final labelStyle =
        TextStyle(fontSize: 10.5, color: labelColor ?? c.muted, fontWeight: FontWeight.w700);
    final grid = gridColor ?? c.muted.withValues(alpha: 0.18);

    return SizedBox(
      height: height,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX == minX ? minX + 1 : maxX,
          minY: invertY ? tr(maxY + pad) : math.max(0, minY - pad),
          maxY: invertY ? tr(math.max(1, minY - pad)) : maxY + pad,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: grid, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: math.max(1, ((maxX - minX) / 6).ceilToDouble()),
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text('${v.toInt()}', style: labelStyle),
                ),
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: compactY ? 40 : 34,
                getTitlesWidget: (v, meta) {
                  if (v == meta.max || v == meta.min) return const SizedBox.shrink();
                  final real = invertY ? -v : v;
                  return SideTitleWidget(
                    meta: meta,
                    child: Text(compactY ? Fmt.compact(real) : real.toStringAsFixed(0),
                        style: labelStyle),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) => c.ink,
              tooltipBorder: BorderSide(color: c.highlight, width: 1.5),
              tooltipBorderRadius: BorderRadius.circular(8),
              getTooltipItems: (spots) => spots.map((s) {
                final ser = series[s.barIndex];
                final y = invertY ? -s.y : s.y;
                return LineTooltipItem(
                  '${ser.label} · $xLabel${s.x.toInt()}\n${compactY ? Fmt.number(y) : y.toStringAsFixed(0)}',
                  TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                );
              }).toList(),
            ),
          ),
          lineBarsData: [
            for (final s in series)
              LineChartBarData(
                spots: [for (final p in s.points) FlSpot(p.$1, tr(p.$2))],
                isCurved: true,
                preventCurveOverShooting: true,
                curveSmoothness: 0.25,
                color: s.color,
                barWidth: s.dashed ? 1.6 : 3.4,
                dashArray: s.dashed ? [5, 4] : null,
                dotData: FlDotData(
                  show: showDots && !s.dashed,
                  getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                      radius: 3.2, color: s.color, strokeWidth: 1.6, strokeColor: c.ink),
                ),
                belowBarData: BarAreaData(
                  show: s.fill,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [s.color.withValues(alpha: 0.28), s.color.withValues(alpha: 0)],
                  ),
                ),
              ),
          ],
        ),
        duration: const Duration(milliseconds: 300),
      ),
    );
  }
}

/// Simple vertical bar chart (e.g. points per gameweek).
class BarSeriesChart extends StatelessWidget {
  const BarSeriesChart({
    super.key,
    required this.values,
    this.height = 180,
    this.highlight,
    this.average,
    this.labelPrefix = 'GW',
    this.decimals = 0,
    this.onBarTap,
  });

  /// (x label value, y).
  final List<(int, double)> values;
  final double height;
  final int? highlight;
  final double? average;
  final String labelPrefix;

  /// Decimal places in the touch tooltip.
  final int decimals;

  /// Called with the index of the bar the user taps.
  final ValueChanged<int>? onBarTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = Theme.of(context).colorScheme.primary;
    if (values.isEmpty) return SizedBox(height: height);
    final maxY = math.max(0.0, values.map((e) => e.$2).reduce(math.max));
    final minV = values.map((e) => e.$2).reduce(math.min);
    final labelStyle = TextStyle(fontSize: 10, color: c.muted, fontWeight: FontWeight.w600);
    final every = math.max(1, (values.length / 8).ceil());
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxY * 1.15 + (maxY > 10 ? 0 : 1),
          minY: minV < 0 ? minV * 1.15 - (minV < -10 ? 0 : 1) : 0,
          gridData: FlGridData(
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => FlLine(color: c.cardBorder, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          extraLinesData: average == null
              ? null
              : ExtraLinesData(horizontalLines: [
                  HorizontalLine(
                    y: average!,
                    color: c.muted,
                    strokeWidth: 1.2,
                    dashArray: [4, 4],
                  ),
                ]),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 34,
                getTitlesWidget: (v, meta) => v == meta.max
                    ? const SizedBox.shrink()
                    : SideTitleWidget(
                        meta: meta, child: Text(_axis(v), style: labelStyle)),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 20,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i % every != 0 && i != values.length - 1) {
                    return const SizedBox.shrink();
                  }
                  return SideTitleWidget(
                    meta: meta,
                    child: Text('${values[i].$1}', style: labelStyle),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchCallback: onBarTap == null
                ? null
                : (event, response) {
                    final spot = response?.spot;
                    if (event is FlTapUpEvent && spot != null) {
                      onBarTap!(spot.touchedBarGroupIndex);
                    }
                  },
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => Theme.of(context).colorScheme.inverseSurface,
              getTooltipItem: (group, gi, rod, ri) => BarTooltipItem(
                '$labelPrefix${values[group.x].$1}\n${rod.toY.toStringAsFixed(decimals)}',
                TextStyle(
                  color: Theme.of(context).colorScheme.onInverseSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: values[i].$2,
                  width: math.max(4, math.min(16, 260 / values.length)),
                  borderRadius: values[i].$2 < 0
                      ? const BorderRadius.vertical(bottom: Radius.circular(4))
                      : const BorderRadius.vertical(top: Radius.circular(4)),
                  color: highlight == values[i].$1 ? p : p.withValues(alpha: 0.55),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

/// Radar chart for comparing normalised player attributes.
class ComparisonRadar extends StatelessWidget {
  const ComparisonRadar({
    super.key,
    required this.axes,
    required this.sets,
    required this.colors,
    this.height = 260,
  });

  final List<String> axes;

  /// One list per player, values normalised 0..1, same length as [axes].
  final List<List<double>> sets;
  final List<Color> colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    if (axes.length < 3 || sets.isEmpty) return SizedBox(height: height);
    return SizedBox(
      height: height,
      child: RadarChart(
        RadarChartData(
          radarShape: RadarShape.polygon,
          tickCount: 4,
          ticksTextStyle: const TextStyle(color: Colors.transparent, fontSize: 1),
          tickBorderData: BorderSide(color: c.cardBorder),
          gridBorderData: BorderSide(color: c.cardBorder, width: 1),
          radarBorderData: BorderSide(color: c.cardBorder),
          titleTextStyle: TextStyle(color: c.muted, fontSize: 11, fontWeight: FontWeight.w700),
          titlePositionPercentageOffset: 0.12,
          getTitle: (i, angle) => RadarChartTitle(text: axes[i]),
          dataSets: [
            // invisible scale anchor so 1.0 is always the outer ring
            RadarDataSet(
              dataEntries: [for (final _ in axes) const RadarEntry(value: 1)],
              fillColor: Colors.transparent,
              borderColor: Colors.transparent,
              entryRadius: 0,
              borderWidth: 0,
            ),
            for (var i = 0; i < sets.length; i++)
              RadarDataSet(
                dataEntries: [for (final v in sets[i]) RadarEntry(value: v.clamp(0, 1))],
                fillColor: colors[i % colors.length].withValues(alpha: 0.18),
                borderColor: colors[i % colors.length],
                entryRadius: 2.5,
                borderWidth: 2,
              ),
          ],
        ),
      ),
    );
  }
}

/// Distinct series colours for multi-player comparisons.
List<Color> comparisonColors(BuildContext context) => [
      Theme.of(context).colorScheme.primary,
      const Color(0xFFF59E0B),
      const Color(0xFF60A5FA),
      const Color(0xFFF472B6),
      const Color(0xFFA78BFA),
    ];

/// Compact axis label: 1.2k, 3.4M, 12.
String _axis(double v) {
  final a = v.abs();
  if (a >= 1e6) return '${(v / 1e6).toStringAsFixed(1)}M';
  if (a >= 1e3) return '${(v / 1e3).toStringAsFixed(a >= 1e4 ? 0 : 1)}k';
  return v.toStringAsFixed(a < 10 && v != v.roundToDouble() ? 1 : 0);
}
