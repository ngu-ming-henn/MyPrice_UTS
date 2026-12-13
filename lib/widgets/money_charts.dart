import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/money.dart';
import 'motion.dart';

// The owner's Money dashboard, Power BI style: stat tiles, a trend, the
// payment mix and the top products. Marks are thin, grids are hairlines,
// numbers are in text colours; series colours are only on the marks.

/// The accent for the one series that matters (profit, bars, meters).
Color _accent(BuildContext context) =>
    context.isDark ? AppColors.primaryOnDark : AppColors.primary;

/// Context series (sales behind profit): a quiet grey.
Color _quiet(BuildContext context) =>
    context.isDark ? const Color(0xFF7A7E96) : const Color(0xFFA3A7B8);

/// Payment colours (validated categorical slots 1-3, light and dark steps):
/// QR blue, card orange, cash aqua. The colour follows the way to pay.
Color payColor(BuildContext context, String method) {
  final dark = context.isDark;
  return switch (method) {
    PaymentMethod.qr =>
      dark ? const Color(0xFF3987E5) : const Color(0xFF2A78D6),
    PaymentMethod.card =>
      dark ? const Color(0xFFD95926) : const Color(0xFFEB6834),
    // Checked with the palette validator: blue, orange, aqua, violet,
    // yellow is a passing order in light and dark (donut, wrapping).
    PaymentMethod.wallet =>
      dark ? const Color(0xFFD28E05) : const Color(0xFFF2A600),
    'points' => dark ? const Color(0xFF9887EF) : const Color(0xFF6A4CE2),
    _ => dark ? const Color(0xFF199E70) : const Color(0xFF1BAF7A),
  };
}

/// A clean tick step (1, 2 or 5 × 10^n) giving about 4 gridlines.
double niceStep(double max) {
  if (max <= 0) return 10;
  final raw = max / 4;
  final magnitude = math
      .pow(10, (math.log(raw) / math.ln10).floor())
      .toDouble();
  for (final m in [1, 2, 5, 10]) {
    if (raw <= m * magnitude) return m * magnitude;
  }
  return 10 * magnitude;
}

/// A dashboard card: title, optional subtitle, then the visual.
class DashCard extends StatelessWidget {
  const DashCard({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

/// A stat tile: label, the value (counting up), a note, and an optional
/// small visual (sparkline or meter) under it.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.valueSen,
    this.valueText,
    this.note,
    this.footer,
    this.hero = false,
    this.negative = false,
  });

  final String label;

  /// Counted up as RM; ignored when [valueText] is given.
  final int valueSen;
  final String? valueText;
  final String? note;
  final Widget? footer;

  /// The one number the dashboard leads with: bigger.
  final bool hero;

  /// A loss: the value turns red.
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style =
        (hero ? theme.textTheme.displaySmall : theme.textTheme.headlineSmall)
            ?.copyWith(
              fontWeight: FontWeight.w700,
              color: negative ? AppColors.error : theme.colorScheme.onSurface,
            );
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(hero ? 18 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: valueText != null
                  ? Text(valueText!, style: style)
                  : CountUp(value: valueSen, style: style, format: formatRM),
            ),
            if (note != null)
              Text(
                note!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (footer != null) ...[const SizedBox(height: 10), footer!],
          ],
        ),
      ),
    );
  }
}

/// Margin as a meter: the fill grows to the percentage on a lighter track
/// of the same colour.
class MarginMeter extends StatelessWidget {
  const MarginMeter({super.key, required this.pct});
  final int pct;

  @override
  Widget build(BuildContext context) {
    final accent = pct < 0 ? AppColors.error : _accent(context);
    return Semantics(
      label: context.tr('Margin {pct}%', {'pct': pct}),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: (pct.abs() / 100).clamp(0, 1)),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => Container(
          height: 8,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(4),
          ),
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: t,
            child: Container(
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A tiny trend line in the quiet grey, today's point in the accent.
class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.values, this.height = 36});
  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(height: height);
    final lo = values.reduce(math.min).toDouble();
    final hi = values.reduce(math.max).toDouble();
    final pad = hi == lo ? 1.0 : (hi - lo) * 0.15;
    return ExcludeSemantics(
      child: SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minY: lo - pad,
            maxY: hi + pad,
            minX: 0,
            maxX: values.length - 1.0,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: const FlTitlesData(show: false),
            lineTouchData: const LineTouchData(enabled: false),
            lineBarsData: [
              LineChartBarData(
                spots: [
                  for (var i = 0; i < values.length; i++)
                    FlSpot(i.toDouble(), values[i].toDouble()),
                ],
                color: _quiet(context),
                barWidth: 2,
                isCurved: true,
                preventCurveOverShooting: true,
                dotData: FlDotData(
                  checkToShowDot: (spot, _) => spot.x == values.length - 1,
                  getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                    radius: 4,
                    color: _accent(context),
                    strokeWidth: 2,
                    strokeColor: Theme.of(context).colorScheme.surface,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sales (grey, for context) and profit (accent, the point) per day, on
/// one RM axis. A legend names both; touch shows the day's numbers.
class SalesProfitChart extends StatelessWidget {
  const SalesProfitChart({
    super.key,
    required this.days,
    required this.salesSen,
    required this.profitSen,
  });

  final List<DateTime> days;
  final List<int> salesSen;
  final List<int> profitSen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accent(context);
    final quiet = _quiet(context);
    final ink = theme.colorScheme.onSurfaceVariant;
    final grid = theme.colorScheme.onSurface.withValues(alpha: 0.08);
    final maxRM = [...salesSen, ...profitSen].fold(0, math.max) / 100;
    final minRM = math.min(0, profitSen.fold(0, math.min) / 100);
    final step = niceStep(maxRM - minRM);
    final maxY = math.max(step, (maxRM / step).ceil() * step);
    final minY = minRM < 0 ? (minRM / step).floor() * step : 0.0;
    final weekly = days.length <= 7;
    final tick = theme.textTheme.labelSmall?.copyWith(
      color: ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    LineChartBarData line(List<int> sen, Color color, {bool wash = false}) =>
        LineChartBarData(
          spots: [
            for (var i = 0; i < sen.length; i++)
              FlSpot(i.toDouble(), sen[i] / 100),
          ],
          color: color,
          barWidth: 2,
          isCurved: true,
          preventCurveOverShooting: true,
          isStrokeCapRound: true,
          isStrokeJoinRound: true,
          dotData: FlDotData(
            // Only the last day gets a dot.
            checkToShowDot: (spot, _) => spot.x == sen.length - 1,
            getDotPainter: (_, _, _, _) => FlDotCirclePainter(
              radius: 4,
              color: color,
              strokeWidth: 2,
              strokeColor: theme.colorScheme.surface,
            ),
          ),
          belowBarData: BarAreaData(
            show: wash,
            color: color.withValues(alpha: 0.1),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 16,
          children: [
            _LineKey(color: accent, label: context.tr('Profit')),
            _LineKey(color: quiet, label: context.tr('Sales')),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 210,
          child: LineChart(
            duration: const Duration(milliseconds: 450),
            LineChartData(
              minX: 0,
              maxX: days.length - 1.0,
              minY: minY,
              maxY: maxY,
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
                    getTitlesWidget: (value, meta) => SideTitleWidget(
                      meta: meta,
                      child: Text(
                        NumberFormat.compact().format(value),
                        style: tick,
                      ),
                    ),
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 26,
                    interval: 1,
                    getTitlesWidget: (value, meta) {
                      final i = value.round();
                      final last = days.length - 1;
                      if (i < 0 || i > last || value != i.toDouble()) {
                        return const SizedBox.shrink();
                      }
                      // 7 days: every day. 30 days: every 5th + today.
                      if (!weekly && i != last && (last - i) % 5 != 0) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          weekly
                              ? dateFormat('EEE').format(days[i])
                              : dateFormat('d/M').format(days[i]),
                          style: tick,
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                getTouchedSpotIndicator: (bar, spots) => [
                  for (final _ in spots)
                    TouchedSpotIndicatorData(
                      FlLine(color: ink.withValues(alpha: 0.4), strokeWidth: 1),
                      FlDotData(
                        getDotPainter: (_, _, bar, _) => FlDotCirclePainter(
                          radius: 4,
                          color: bar.color ?? accent,
                          strokeWidth: 2,
                          strokeColor: theme.colorScheme.surface,
                        ),
                      ),
                    ),
                ],
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => const Color(0xFF263238),
                  tooltipBorderRadius: BorderRadius.circular(8),
                  fitInsideHorizontally: true,
                  fitInsideVertically: true,
                  getTooltipItems: (spots) => [
                    for (final s in spots)
                      LineTooltipItem(
                        s.barIndex == 0
                            ? '${dateFormat('EEE, d MMM').format(days[s.x.round()])}\n'
                                  '${context.tr('Profit')} ${formatRM((s.y * 100).round())}'
                            : '${context.tr('Sales')} ${formatRM((s.y * 100).round())}',
                        TextStyle(
                          color: Colors.white,
                          fontWeight: s.barIndex == 0
                              ? FontWeight.w700
                              : FontWeight.w400,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              // Profit first (drawn on top of the grey sales line).
              lineBarsData: [
                line(profitSen, accent, wash: true),
                line(salesSen, quiet),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LineKey extends StatelessWidget {
  const _LineKey({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 16,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

/// How students paid: a donut (a 2px gap between parts) with the total in
/// the middle, and a legend that also lists each amount and share.
class PaymentMixChart extends StatelessWidget {
  const PaymentMixChart({super.key, required this.totals});
  final SalesTotals totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parts = [
      (PaymentMethod.qr, 'TNG eWallet / DuitNow QR', totals.qrSen),
      (PaymentMethod.card, 'Card', totals.cardSen),
      (PaymentMethod.cash, 'Cash', totals.cashSen),
      ('points', 'Green points (rewards)', totals.pointsSen),
      (PaymentMethod.wallet, 'SmartShop wallet', totals.walletSen),
    ];
    final total = totals.salesSen;
    final shown = parts.where((p) => p.$3 > 0).toList();
    return LayoutBuilder(
      builder: (context, box) {
        final narrow = box.maxWidth < 330;
        final donut = SizedBox.square(
          dimension: 150,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ExcludeSemantics(
                child: PieChart(
                  duration: const Duration(milliseconds: 600),
                  PieChartData(
                    startDegreeOffset: -90,
                    sectionsSpace: shown.length > 1 ? 2 : 0,
                    centerSpaceRadius: 50,
                    pieTouchData: PieTouchData(enabled: false),
                    sections: total == 0
                        ? [
                            PieChartSectionData(
                              value: 1,
                              color: theme.colorScheme.outlineVariant,
                              radius: 18,
                              showTitle: false,
                            ),
                          ]
                        : [
                            for (final p in shown)
                              PieChartSectionData(
                                value: p.$3.toDouble(),
                                color: payColor(context, p.$1),
                                radius: 18,
                                showTitle: false,
                              ),
                          ],
                  ),
                ),
              ),
              // Inside the hole (radius 50), whatever the text size.
              SizedBox(
                width: 84,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      context.tr('Total'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    FittedBox(
                      child: Text(
                        formatRM(total),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
        final legend = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in parts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: payColor(context, p.$1),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(p.$2),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            total == 0
                                ? '–'
                                : '${formatRM(p.$3)} · '
                                      '${(p.$3 * 100 / total).round()}%',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
        return narrow
            ? Column(children: [donut, const SizedBox(height: 12), legend])
            : Row(
                children: [
                  donut,
                  const SizedBox(width: 18),
                  Expanded(child: legend),
                ],
              );
      },
    );
  }
}

/// Products by profit as horizontal bars (one colour), the amount at the
/// tip. The longest bar is the best product.
class TopProductBars extends StatelessWidget {
  const TopProductBars({super.key, required this.items});
  final List<ProductSales> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accent(context);
    final top = items.fold(1, (m, p) => math.max(m, p.profitSen!.abs()));
    final valueStyle = theme.textTheme.labelLarge?.copyWith(
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    // The widest amount, at the current text size: the bars share the rest,
    // so every bar is on the same scale and no amount gets cut off.
    final scaler = MediaQuery.textScalerOf(context);
    final valueWidth = items.fold(0.0, (w, p) {
      final painter = TextPainter(
        text: TextSpan(text: formatRM(p.profitSen!), style: valueStyle),
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout();
      return math.max(w, painter.width);
    });
    return Column(
      children: [
        for (final (i, p) in items.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Semantics(
              label:
                  '${p.name}: ${formatRM(p.profitSen!)}, '
                  '${context.tr('{units} sold', {'units': p.units})}',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        context.tr('{units} sold', {'units': p.units}),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  LayoutBuilder(
                    builder: (context, box) => Row(
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: p.profitSen!.abs() / top),
                          duration: Duration(milliseconds: 700 + i * 90),
                          curve: Curves.easeOutCubic,
                          builder: (context, t, _) => Container(
                            width: math.max(
                              4,
                              (box.maxWidth - valueWidth - 12) * t,
                            ),
                            height: 10,
                            decoration: BoxDecoration(
                              color: p.profitSen! < 0
                                  ? AppColors.error
                                  : accent,
                              borderRadius: const BorderRadius.horizontal(
                                right: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(formatRM(p.profitSen!), style: valueStyle),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
