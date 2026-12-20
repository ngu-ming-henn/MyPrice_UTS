import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/money.dart';
import '../../viewmodels/staff/money_view_model.dart';
import '../../widgets/closing_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/floating_nav_bar.dart';
import '../../widgets/money_charts.dart';
import '../../widgets/motion.dart';

/// Money tab: profit for today / 7 / 30 days, the products that earn the
/// most and the least, and the closing history. Numbers from
/// [MoneyViewModel].
class MoneyScreen extends StatelessWidget {
  const MoneyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MoneyViewModel>();
    final report = vm.report;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Money')),
        actions: [
          IconButton(
            tooltip: context.tr('Sales & sustainability report'),
            icon: const Icon(Icons.bar_chart),
            onPressed: () => context.push('/staff/reports'),
          ),
        ],
      ),
      body: vm.error != null
          ? ErrorView(error: vm.error!)
          : report == null
          ? const LoadingView()
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + context.navBarRoom),
              children: [
                SegmentedButton<int>(
                  segments: [
                    ButtonSegment(value: 1, label: Text(context.tr('Today'))),
                    ButtonSegment(value: 7, label: Text(context.tr('7 days'))),
                    ButtonSegment(
                      value: 30,
                      label: Text(context.tr('30 days')),
                    ),
                  ],
                  selected: {vm.days},
                  onSelectionChanged: (s) => vm.showDays(s.first),
                ),
                const SizedBox(height: 16),
                AnimatedOpacity(
                  opacity: vm.refreshing ? 0.5 : 1,
                  duration: const Duration(milliseconds: 200),
                  child: _MoneyBody(vm: vm, report: report),
                ),
              ],
            ),
    );
  }
}

class _MoneyBody extends StatelessWidget {
  const _MoneyBody({required this.vm, required this.report});
  final MoneyViewModel vm;
  final MoneyReport report;

  @override
  Widget build(BuildContext context) {
    final t = report.totals;
    final closings = vm.closings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Dashboard(vm: vm, report: report),
        if (t.unitsWithoutCost > 0) ...[
          const SizedBox(height: 12),
          Card(
            color: AppColors.warning.withValues(alpha: 0.1),
            child: ListTile(
              leading: const Icon(Icons.info_outline, color: AppColors.warning),
              title: Text(
                context.tr(
                  '{count} item(s) sold have no cost price, so the profit '
                  'leaves them out.',
                  {'count': t.unitsWithoutCost},
                ),
              ),
              subtitle: Text(context.tr('Add cost prices in Products.')),
              onTap: () => context.push('/staff/products'),
            ),
          ),
        ],
        if (report.worst.isNotEmpty) ...[
          SectionHeader(title: context.tr('Earns the least')),
          _ProductList(items: report.worst, empty: ''),
        ],
        // Waste vs deals is in Reports, campus weeks in the Campus calendar.
        SectionHeader(
          title: vm.shortDays == 0
              ? context.tr('Closing history')
              : context.tr('Closing history · {count} day(s) short', {
                  'count': vm.shortDays,
                }),
        ),
        if (closings.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_clock),
              title: Text(context.tr('No closed days in this period.')),
              subtitle: Text(
                context.tr('Tap "Close shop" on the Dashboard every evening.'),
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final c in closings)
                  ListTile(
                    onTap: () => _showClosing(context, c),
                    title: Text(dateFormat('EEE, d MMM').format(c.day)),
                    subtitle: Text(
                      context.tr('Sales {sales} · Profit {profit}', {
                        'sales': formatRM(c.salesSen),
                        'profit': formatRM(c.profitSen),
                      }),
                    ),
                    trailing: CashCheckPill(closing: c, compact: true),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  void _showClosing(BuildContext context, DayClosing closing) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: ClosingSummaryCard(closing: closing),
          ),
        ),
      );
}

/// Products with their units, profit and margin.
class _ProductList extends StatelessWidget {
  const _ProductList({required this.items, required this.empty});
  final List<ProductSales> items;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (items.isEmpty) {
      return Card(
        child: Padding(padding: const EdgeInsets.all(16), child: Text(empty)),
      );
    }
    return Card(
      child: Column(
        children: [
          for (final p in items)
            ListTile(
              dense: true,
              title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                context.tr('{units} sold · {sales} · margin {pct}%', {
                  'units': p.units,
                  'sales': formatRM(p.salesSen),
                  'pct': p.marginPct ?? 0,
                }),
              ),
              trailing: Text(
                formatRM(p.profitSen!),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: p.profitSen! < 0 ? AppColors.error : context.eco,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The top of the Money tab, Power BI style: profit as the lead number,
/// sales / margin / basket tiles, the trend, how students paid and the
/// products that earn the most.
class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.vm, required this.report});
  final MoneyViewModel vm;
  final MoneyReport report;

  @override
  Widget build(BuildContext context) {
    final t = report.totals;
    final period = switch (vm.days) {
      1 => context.tr('Today'),
      7 => context.tr('Last 7 days'),
      _ => context.tr('Last 30 days'),
    };
    final profits = [for (final d in report.dailyProfit) d.sen];
    // The trend skips days the koperasi was closed (weekends) with no
    // sales, so a weekend does not look like sales crashing.
    final open = [
      for (var i = 0; i < report.dailyProfit.length; i++)
        if (AppRules.openWeekdays.contains(report.dailyProfit[i].day.weekday) ||
            report.dailySalesSen[i] != 0)
          i,
    ];
    final tiles = [
      StatTile(
        label: context.tr('Sales'),
        valueSen: t.salesSen,
        note: context.tr('{count} orders', {'count': t.orderCount}),
        footer: vm.days > 1
            ? Sparkline(values: [for (final i in open) report.dailySalesSen[i]])
            : null,
      ),
      StatTile(
        label: context.tr('Margin'),
        valueSen: 0,
        valueText: t.marginPct == null ? '–' : '${t.marginPct}%',
        note: context.tr('Cost {cost}', {'cost': formatRM(t.costSen)}),
        footer: t.marginPct == null ? null : MarginMeter(pct: t.marginPct!),
      ),
      StatTile(
        label: context.tr('Average basket'),
        valueSen: report.basketSen,
        note: context.tr('per order'),
      ),
      StatTile(
        label: context.tr('Saved by deals'),
        valueSen: t.saveFoodSen,
        note: context.tr('Waste {waste}', {'waste': formatRM(report.wasteSen)}),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FadeSlideIn(
          child: StatTile(
            hero: true,
            label: context.tr('Profit · {period}', {'period': period}),
            valueSen: t.profitSen,
            negative: t.profitSen < 0,
            note: context.tr('Sales minus cost price'),
            footer: vm.days > 1
                ? Sparkline(
                    values: [for (final i in open) profits[i]],
                    height: 44,
                  )
                : null,
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, box) {
            // Two tiles a row on a phone, four on a wide screen; the tiles
            // in a row are as tall as the tallest (e.g. Margin's meter).
            final perRow = box.maxWidth >= 640 ? 4 : 2;
            return Column(
              children: [
                for (var r = 0; r < tiles.length; r += perRow)
                  Padding(
                    padding: EdgeInsets.only(top: r == 0 ? 0 : 10),
                    child: IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = r; i < r + perRow; i++) ...[
                            if (i > r) const SizedBox(width: 10),
                            Expanded(
                              child: i < tiles.length
                                  ? FadeSlideIn(
                                      delay: stagger(i + 1),
                                      child: tiles[i],
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        if (vm.days > 1) ...[
          const SizedBox(height: 12),
          FadeSlideIn(
            delay: stagger(5),
            child: DashCard(
              title: context.tr('Sales and profit'),
              subtitle: context.tr(
                'Per day, in RM. Touch the chart for a day.',
              ),
              child: SalesProfitChart(
                days: [for (final i in open) report.dailyProfit[i].day],
                salesSen: [for (final i in open) report.dailySalesSen[i]],
                profitSen: [for (final i in open) profits[i]],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: stagger(6),
          child: DashCard(
            title: context.tr('How students paid'),
            subtitle: context.tr(
              'Cash goes in the drawer; QR and card to the bank.',
            ),
            child: PaymentMixChart(totals: t),
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: stagger(7),
          child: DashCard(
            title: context.tr('Earns the most'),
            subtitle: context.tr('Profit per product in this period.'),
            child: report.best.isEmpty
                ? Text(
                    context.tr(
                      'No sales with a cost price in this period yet.',
                    ),
                  )
                : TopProductBars(items: report.best),
          ),
        ),
      ],
    );
  }
}
