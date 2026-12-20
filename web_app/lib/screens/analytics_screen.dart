import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/models/analytics_report.dart';
import 'package:smartshop/widgets/common.dart';
import 'package:smartshop/widgets/money_charts.dart';

import '../csv_download.dart';
import '../viewmodels/admin_analytics_view_model.dart';
import '../widgets/admin_charts.dart';
import '../widgets/admin_widgets.dart';

/// Web Admin Analytics, Power BI style: slicers, KPI cards with the change
/// against the previous period, and linked charts, all from the collected
/// orders; the data can be exported as CSV ([AdminAnalyticsViewModel]).
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});

  static const _hourFrom = 7, _hourTo = 21;

  static String paymentLabel(String key) => switch (key) {
    PaymentMethod.cash => 'Cash',
    PaymentMethod.qr => 'TNG eWallet / DuitNow QR',
    PaymentMethod.card => 'Card',
    PaymentMethod.wallet => 'SmartShop wallet',
    _ => 'Green points (rewards)',
  };

  static Color paymentColor(String key) => switch (key) {
    PaymentMethod.cash => const Color(0xFF00897B),
    PaymentMethod.qr => const Color(0xFF3A57E8),
    PaymentMethod.card => const Color(0xFFE65100),
    PaymentMethod.wallet => const Color(0xFF6A1B9A),
    _ => const Color(0xFF2E7D32),
  };

  void _export(BuildContext context) {
    final file = context.read<AdminAnalyticsViewModel>().csv;
    if (file == null) return;
    downloadCsv(file.name, file.csv);
    showSnack(context, 'Downloaded ${file.name}');
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminAnalyticsViewModel>();
    if (vm.error != null) return ErrorView(error: vm.error!);
    final r = vm.report;
    if (r == null) return const LoadingView();
    final k = r.kpis, p = r.previous;
    final peak = r.peakHour;
    // The lines skip days the koperasi was closed (weekends) with no sales,
    // so a weekend does not look like sales crashing (as in the app).
    final open = [
      for (final d in r.trend)
        if (AppRules.openWeekdays.contains(d.day.weekday) || d.salesSen != 0) d,
    ];
    final theme = Theme.of(context);
    final period = vm.days == 1 ? 'today' : 'the last ${vm.days} days';
    return PageBody(
      children: [
        PageHeader(
          title: 'Sales analytics',
          subtitle:
              'Live from SmartShop orders · ${formatDate(r.since)} – '
              '${formatDate(r.trend.last.day)}',
          actions: [
            FilledButton.icon(
              onPressed: r.rows.isEmpty ? null : () => _export(context),
              icon: const Icon(Icons.download),
              label: const Text('Export CSV (Excel / Power BI)'),
            ),
          ],
        ),
        _Slicers(vm: vm),
        const SizedBox(height: 14),
        AnimatedOpacity(
          opacity: vm.refreshing ? 0.5 : 1,
          duration: const Duration(milliseconds: 200),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // One row of six on a big screen, two rows of three on a
              // laptop or tablet.
              CardGrid(
                minWidth: 220,
                children: [
                  KpiCard(
                    label: 'Sales',
                    value: formatRM(k.salesSen),
                    icon: Icons.payments_outlined,
                    color: context.brand,
                    changePct: changePct(k.salesSen, p.salesSen),
                    trend: [for (final d in open) d.salesSen],
                  ),
                  KpiCard(
                    label: 'Profit',
                    value: formatRM(k.profitSen),
                    icon: Icons.trending_up,
                    color: AppColors.eco,
                    changePct: changePct(k.profitSen, p.profitSen),
                    trend: [for (final d in open) d.profitSen],
                  ),
                  KpiCard(
                    label: 'Orders',
                    value: '${k.orders}',
                    icon: Icons.receipt_long_outlined,
                    color: const Color(0xFF00897B),
                    changePct: changePct(k.orders, p.orders),
                    trend: [for (final d in open) d.orders],
                  ),
                  KpiCard(
                    label: 'Average basket',
                    value: formatRM(k.basketSen),
                    icon: Icons.shopping_basket_outlined,
                    color: const Color(0xFFB26A00),
                    changePct: changePct(k.basketSen, p.basketSen),
                  ),
                  KpiCard(
                    label: 'Margin',
                    value: k.marginPct == null ? '–' : '${k.marginPct}%',
                    icon: Icons.percent,
                    color: const Color(0xFF6A1B9A),
                    note: k.marginPct == null
                        ? 'add cost prices in the app'
                        : 'profit ÷ sales with a cost price',
                  ),
                  KpiCard(
                    label: 'Pre-order share',
                    value: '${k.preorderSharePct}%',
                    icon: Icons.phone_android,
                    color: const Color(0xFFC2185B),
                    note: 'target 20% (ITPM MOV)',
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PanelRow(
                flex: const [3, 2],
                children: [
                  Panel(
                    title: 'Sales and profit',
                    subtitle: 'Per day, in RM. Touch the chart for a day.',
                    child: SalesProfitChart(
                      days: [for (final d in open) d.day],
                      salesSen: [for (final d in open) d.salesSen],
                      profitSen: [for (final d in open) d.profitSen],
                    ),
                  ),
                  Panel(
                    title: 'How customers paid',
                    subtitle: 'Cash goes in the drawer; the rest to the bank',
                    center: true,
                    child: DonutChart(
                      centerLabel: 'Total',
                      slices: [
                        for (final (key, sen) in r.paymentSen)
                          (paymentLabel(key), sen, paymentColor(key)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PanelRow(
                flex: const [3, 2],
                children: [
                  Panel(
                    title: 'Busiest hours',
                    subtitle: peak == null
                        ? 'Orders by hour of the day'
                        : 'Orders by hour · busiest at '
                              '${formatTime(DateTime(2000, 1, 1, peak))}',
                    grow: true,
                    child: ColumnChart(
                      values: r.ordersByHour.sublist(_hourFrom, _hourTo),
                      labelOf: (i) => '${i + _hourFrom}',
                      tooltipOf: (i) =>
                          '${r.ordersByHour[i + _hourFrom]} orders · '
                          '${formatRM(r.salesByHour[i + _hourFrom])}\n'
                          '${formatTime(DateTime(2000, 1, 1, i + _hourFrom))}',
                      highlight: peak == null ? null : peak - _hourFrom,
                    ),
                  ),
                  Panel(
                    title: 'Sales by category',
                    subtitle: 'Which shelves earn the most',
                    center: true,
                    child: BarList(items: r.categorySen),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PanelRow(
                flex: const [3, 2],
                children: [
                  Panel(
                    title: 'Top products',
                    subtitle: 'By sales in $period',
                    child: _TopProducts(report: r),
                  ),
                  Panel(
                    title: 'Pre-order vs counter',
                    subtitle: 'Sustainability goals from the ITPM proposal',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DonutChart(
                          centerLabel: 'Sales',
                          size: 150,
                          slices: [
                            (
                              'Pre-orders (app)',
                              r.preorderSen,
                              chartPalette[0],
                            ),
                            ('Counter sales', r.counterSen, chartPalette[2]),
                          ].where((s) => s.$2 > 0).toList(),
                        ),
                        const Divider(height: 28),
                        _Metric(
                          icon: Icons.shopping_bag_outlined,
                          label: 'Plastic bags avoided',
                          value: '${r.bagsAvoided}',
                        ),
                        _Metric(
                          icon: Icons.receipt_outlined,
                          label: 'Paper receipts avoided',
                          value: '${r.receiptsAvoided}',
                        ),
                        _Metric(
                          icon: Icons.eco_outlined,
                          label: 'Items saved from waste (deals)',
                          value: '${r.dealUnits}',
                        ),
                        _Metric(
                          icon: Icons.percent,
                          label: 'Pre-orders with no plastic bag',
                          value: '${k.noBagPct}%',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                'Counts the orders collected (money taken) in the period. With '
                'a category chosen, an order counts only its items in that '
                'category. The arrows compare with the ${vm.days} days before; the '
                'lines skip closed days without sales.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The filters at the top, like Power BI slicers.
class _Slicers extends StatelessWidget {
  const _Slicers({required this.vm});
  final AdminAnalyticsViewModel vm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: theme.textTheme.labelMedium),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 28,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                label('Period'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 7, label: Text('7 days')),
                    ButtonSegment(value: 30, label: Text('30 days')),
                    ButtonSegment(value: 90, label: Text('90 days')),
                  ],
                  selected: {vm.days},
                  onSelectionChanged: (s) => vm.showDays(s.first),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                label('Order type'),
                SegmentedButton<OrderKind>(
                  segments: const [
                    ButtonSegment(value: OrderKind.all, label: Text('All')),
                    ButtonSegment(
                      value: OrderKind.preorder,
                      label: Text('Pre-orders'),
                    ),
                    ButtonSegment(
                      value: OrderKind.counter,
                      label: Text('Counter'),
                    ),
                  ],
                  selected: {vm.kind},
                  onSelectionChanged: (s) => vm.showKind(s.first),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                label('Category'),
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String?>(
                    initialValue: vm.category,
                    isDense: true,
                    // Long names are cut short instead of overflowing.
                    isExpanded: true,
                    decoration: const InputDecoration(isDense: true),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('All categories'),
                      ),
                      for (final c in vm.categories)
                        DropdownMenuItem(value: c, child: Text(c)),
                    ],
                    onChanged: vm.showCategory,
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

class _TopProducts extends StatelessWidget {
  const _TopProducts({required this.report});
  final AnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = report.products.take(8).toList();
    if (top.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No sales in this period',
            style: theme.textTheme.bodySmall,
          ),
        ),
      );
    }
    final total = report.kpis.salesSen == 0 ? 1 : report.kpis.salesSen;
    final head = theme.textTheme.labelMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Table(
      columnWidths: const {
        0: FixedColumnWidth(30),
        1: FlexColumnWidth(3),
        2: FlexColumnWidth(1.6),
        3: FlexColumnWidth(1),
        4: FlexColumnWidth(1.4),
        5: FlexColumnWidth(1.6),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            Text('#', style: head),
            Text('Product', style: head),
            Text('Category', style: head),
            Text('Sold', style: head, textAlign: TextAlign.right),
            Text('Sales', style: head, textAlign: TextAlign.right),
            Text('Share', style: head, textAlign: TextAlign.right),
          ],
        ),
        for (final (i, p) in top.indexed)
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('${i + 1}', style: theme.textTheme.bodySmall),
              ),
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium,
              ),
              Text(p.category, style: theme.textTheme.bodySmall),
              Text('${p.units}', textAlign: TextAlign.right),
              Text(
                formatRM(p.salesSen),
                textAlign: TextAlign.right,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 12),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: p.salesSen / total,
                    minHeight: 8,
                    color: chartPalette[i % chartPalette.length],
                    backgroundColor: context.colors.surfaceContainerHighest,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.eco),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
