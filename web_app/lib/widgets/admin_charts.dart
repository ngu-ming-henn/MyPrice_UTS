import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:smartshop/core/utils/format.dart';

/// Colours for categories and slices, readable on white and in dark mode.
const chartPalette = [
  Color(0xFF3A57E8),
  Color(0xFF2E7D32),
  Color(0xFFD4AF37),
  Color(0xFFE65100),
  Color(0xFF6A1B9A),
  Color(0xFF00897B),
  Color(0xFFC2185B),
  Color(0xFF546E7A),
];

TextStyle? _tick(BuildContext context) =>
    Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// A donut with the total in the middle and a legend with each slice's
/// value and share.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.slices,
    required this.centerLabel,
    this.format = formatRM,
    this.size = 170,
  });

  final List<(String, int, Color)> slices;
  final String centerLabel;
  final String Function(int) format;
  final double size;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = slices.fold(0, (s, x) => s + x.$2);
    if (total == 0) {
      return SizedBox(
        height: size,
        child: Center(
          child: Text(
            'No data in this period',
            style: theme.textTheme.bodySmall,
          ),
        ),
      );
    }
    final donut = SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sectionsSpace: 2,
              centerSpaceRadius: size * 0.32,
              startDegreeOffset: -90,
              sections: [
                for (final (_, value, color) in slices)
                  PieChartSectionData(
                    value: value.toDouble(),
                    color: color,
                    radius: size * 0.16,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(centerLabel, style: theme.textTheme.labelSmall),
              FittedBox(
                child: Text(
                  format(total),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    final legend = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (label, value, color) in slices)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(label, style: theme.textTheme.bodySmall)),
                const SizedBox(width: 8),
                Text(
                  '${format(value)} · ${(value * 100 / total).round()}%',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
    return LayoutBuilder(
      // The legend goes under the donut unless there is room for both.
      builder: (context, box) => box.maxWidth < 520
          ? Column(children: [donut, const SizedBox(height: 12), legend])
          : Row(
              children: [
                donut,
                const SizedBox(width: 20),
                Expanded(child: legend),
              ],
            ),
    );
  }
}

/// Columns for a count or an amount per slot (hours, days), with tooltips.
/// [height] tall, or as tall as its box when that is bounded (a growing
/// [Panel]).
class ColumnChart extends StatelessWidget {
  const ColumnChart({
    super.key,
    required this.values,
    required this.labelOf,
    required this.tooltipOf,
    this.color = const Color(0xFF3A57E8),
    this.highlight,
    this.height = 220,
    this.labelEvery = 1,
  });

  final List<int> values;
  final String Function(int i) labelOf;
  final String Function(int i) tooltipOf;
  final Color color;

  /// A slot drawn in gold (e.g. the busiest hour).
  final int? highlight;
  final double height;
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grid = theme.colorScheme.onSurface.withValues(alpha: 0.08);
    final maxV = math.max(1, values.fold(0, math.max)).toDouble();
    final step = _niceStep(maxV);
    final maxY = (maxV / step).ceil() * step;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = (box.maxWidth - 44) / values.length;
        return SizedBox(
          height: box.hasBoundedHeight ? box.maxHeight : height,
          child: BarChart(
            BarChartData(
              minY: 0,
              maxY: maxY,
              alignment: BarChartAlignment.spaceAround,
              borderData: FlBorderData(
                show: true,
                border: Border(bottom: BorderSide(color: grid)),
              ),
              gridData: FlGridData(
                drawVerticalLine: false,
                horizontalInterval: step,
                getDrawingHorizontalLine: (_) =>
                    FlLine(color: grid, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 40,
                    interval: step,
                    getTitlesWidget: (v, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        NumberFormat.compact().format(v),
                        style: _tick(context),
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    getTitlesWidget: (v, meta) {
                      final i = v.toInt();
                      if (i % labelEvery != 0 && i != values.length - 1) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(labelOf(i), style: _tick(context)),
                      );
                    },
                  ),
                ),
              ),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (_) => const Color(0xFF263238),
                  tooltipBorderRadius: BorderRadius.circular(8),
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItem: (group, _, _, _) => BarTooltipItem(
                    tooltipOf(group.x),
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < values.length; i++)
                  BarChartGroupData(
                    x: i,
                    barRods: [
                      BarChartRodData(
                        toY: values[i].toDouble(),
                        width: math.min(22, slot * 0.62),
                        color: i == highlight ? const Color(0xFFD4AF37) : color,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(4),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

double _niceStep(double max) {
  final raw = max / 4;
  if (raw <= 1) return 1;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  for (final m in [1, 2, 5, 10]) {
    if (raw <= m * magnitude) return m * magnitude;
  }
  return 10 * magnitude;
}

/// Horizontal bars, largest first: a name, a bar and its value.
class BarList extends StatelessWidget {
  const BarList({
    super.key,
    required this.items,
    this.format = formatRM,
    this.colors = chartPalette,
    this.trailing,
  });

  final List<(String, int)> items;
  final String Function(int) format;
  final List<Color> colors;

  /// Extra text after the value, e.g. "12 sold".
  final String Function(int i)? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No data in this period',
            style: theme.textTheme.bodySmall,
          ),
        ),
      );
    }
    final top = math.max(1, items.first.$2);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (label, value)) in items.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        height: 14,
                        width: math.max(4, box.maxWidth * value / top),
                        decoration: BoxDecoration(
                          color: colors[i % colors.length],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 120,
                  child: Text(
                    trailing == null
                        ? format(value)
                        : '${format(value)} · ${trailing!(i)}',
                    textAlign: TextAlign.right,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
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
