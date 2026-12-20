import '../core/constants.dart';
import '../core/utils/format.dart';
import 'order.dart';
import 'product.dart';

/// Which orders the web admin's Analytics page looks at (its "slicers").
enum OrderKind { all, preorder, counter }

/// One product's sales in the period.
class ProductLine {
  ProductLine(this.productId, this.name, this.category);
  final String productId;
  final String name;
  final String category;
  int units = 0;
  int salesSen = 0;
}

/// One day of the trend.
class DayPoint {
  const DayPoint(this.day, this.salesSen, this.profitSen, this.orders);
  final DateTime day;
  final int salesSen;
  final int profitSen;
  final int orders;
}

/// The headline numbers of a period.
class Kpis {
  const Kpis({
    required this.salesSen,
    required this.profitSen,
    required this.costedSalesSen,
    required this.orders,
    required this.units,
    required this.preorders,
    required this.noBagPreorders,
  });

  static const empty = Kpis(
    salesSen: 0,
    profitSen: 0,
    costedSalesSen: 0,
    orders: 0,
    units: 0,
    preorders: 0,
    noBagPreorders: 0,
  );

  final int salesSen;

  /// Sales minus cost, only for items that have a cost price.
  final int profitSen;

  /// The sales [profitSen] is worked out from (items with a cost price).
  final int costedSalesSen;
  final int orders;
  final int units;
  final int preorders;
  final int noBagPreorders;

  int get basketSen => orders == 0 ? 0 : salesSen ~/ orders;

  int? get marginPct =>
      costedSalesSen == 0 ? null : (profitSen * 100 / costedSalesSen).round();

  int get preorderSharePct =>
      orders == 0 ? 0 : (preorders * 100 / orders).round();

  int get noBagPct =>
      preorders == 0 ? 0 : (noBagPreorders * 100 / preorders).round();
}

/// Percentage change from [before] to [now]; null when there was nothing
/// before to compare with.
int? changePct(int now, int before) =>
    before == 0 ? null : ((now - before) * 100 / before).round();

/// The web admin's Analytics page (Power BI style): KPIs with the change
/// against the previous period, the daily trend, busy hours, how students
/// paid, sales by category and by product, pre-order vs counter, and the
/// sustainability counts. Built from the collected orders (the money really
/// taken), filtered by the slicers: [kind] and [category] (null = all).
/// With a category, an order counts only its items in that category.
class AnalyticsReport {
  AnalyticsReport._({
    required this.since,
    required this.days,
    required this.kpis,
    required this.previous,
    required this.trend,
    required this.salesByHour,
    required this.ordersByHour,
    required this.paymentSen,
    required this.categorySen,
    required this.products,
    required this.preorderSen,
    required this.counterSen,
    required this.bagsAvoided,
    required this.receiptsAvoided,
    required this.dealUnits,
    required this.rows,
  });

  final DateTime since;
  final int days;
  final Kpis kpis;

  /// The same numbers for the period just before (for "▲ 12%").
  final Kpis previous;
  final List<DayPoint> trend;

  /// Index = hour of the day (0–23).
  final List<int> salesByHour;
  final List<int> ordersByHour;

  /// What came in by each way to pay (a PaymentMethod, or 'points' for the
  /// green points discount), largest first.
  final List<(String, int)> paymentSen;

  /// Sales by product category, largest first.
  final List<(String, int)> categorySen;

  /// Products by sales, largest first.
  final List<ProductLine> products;
  final int preorderSen;
  final int counterSen;
  final int bagsAvoided;
  final int receiptsAvoided;
  final int dealUnits;

  /// One row per item sold, for the CSV export.
  final List<AnalyticsRow> rows;

  /// The busiest hour (by orders), or null without orders.
  int? get peakHour {
    var best = -1;
    for (var h = 0; h < 24; h++) {
      if (ordersByHour[h] > 0 &&
          (best < 0 || ordersByHour[h] > ordersByHour[best])) {
        best = h;
      }
    }
    return best < 0 ? null : best;
  }

  factory AnalyticsReport.build({
    required List<Order> orders,
    required Map<String, Product> products,
    required Map<String, int> costs,
    required DateTime today,
    required int days,
    OrderKind kind = OrderKind.all,
    String? category,
  }) {
    final since = DateTime(today.year, today.month, today.day - (days - 1));
    final before = DateTime(since.year, since.month, since.day - days);
    String categoryOf(OrderItem i) =>
        products[i.productId]?.category ?? 'Others';

    bool kindMatches(Order o) => switch (kind) {
      OrderKind.all => true,
      OrderKind.preorder => o.isPreorder,
      OrderKind.counter => !o.isPreorder,
    };

    // The items of [o] that the category slicer keeps.
    List<OrderItem> itemsOf(Order o) => category == null
        ? o.items
        : [
            for (final i in o.items)
              if (categoryOf(i) == category) i,
          ];

    final sold = [
      for (final o in orders)
        if (o.isCollected && kindMatches(o) && itemsOf(o).isNotEmpty) o,
    ];
    int dayOf(Order o) => daysUntil(o.paidTime, from: since);

    Kpis kpisFor(Iterable<Order> list) {
      var sales = 0, profit = 0, costed = 0, units = 0, pre = 0, noBag = 0;
      for (final o in list) {
        for (final i in itemsOf(o)) {
          sales += i.lineTotalSen;
          units += i.qty;
          final cost = costs[i.productId];
          if (cost != null) {
            costed += i.lineTotalSen;
            profit += i.lineTotalSen - cost * i.qty;
          }
        }
        if (o.isPreorder) {
          pre++;
          if (o.noPlasticBag) noBag++;
        }
      }
      return Kpis(
        salesSen: sales,
        profitSen: profit,
        costedSalesSen: costed,
        orders: list.length,
        units: units,
        preorders: pre,
        noBagPreorders: noBag,
      );
    }

    final current = [
      for (final o in sold)
        if (dayOf(o) >= 0 && dayOf(o) < days) o,
    ];
    final earlier = [
      for (final o in sold)
        if (!o.paidTime.isBefore(before) && o.paidTime.isBefore(since)) o,
    ];

    final daySales = List.filled(days, 0);
    final dayProfit = List.filled(days, 0);
    final dayOrders = List.filled(days, 0);
    final hourSales = List.filled(24, 0);
    final hourOrders = List.filled(24, 0);
    final payment = <String, int>{};
    final byCategory = <String, int>{};
    final byProduct = <String, ProductLine>{};
    var preorderSen = 0, counterSen = 0, bags = 0, receipts = 0, deals = 0;
    final rows = <AnalyticsRow>[];

    for (final o in current) {
      final d = dayOf(o);
      final hour = o.paidTime.hour;
      var orderSen = 0;
      for (final i in itemsOf(o)) {
        final cat = categoryOf(i);
        orderSen += i.lineTotalSen;
        final cost = costs[i.productId];
        if (cost != null) dayProfit[d] += i.lineTotalSen - cost * i.qty;
        byCategory[cat] = (byCategory[cat] ?? 0) + i.lineTotalSen;
        final line = byProduct.putIfAbsent(
          i.productId,
          () => ProductLine(i.productId, i.name, cat),
        );
        line.units += i.qty;
        line.salesSen += i.lineTotalSen;
        if (i.isSaveFood) deals += i.qty;
        rows.add(AnalyticsRow(o, i, cat));
      }
      daySales[d] += orderSen;
      dayOrders[d]++;
      hourSales[hour] += orderSen;
      hourOrders[hour]++;
      if (o.isPreorder) {
        preorderSen += orderSen;
      } else {
        counterSen += orderSen;
      }
      if (o.noPlasticBag) bags++;
      if (o.userId != null) receipts++;
      // The green points discount is shared over the items kept.
      final points = o.totalSen == 0
          ? 0
          : (o.pointsDiscountSen * orderSen / o.totalSen).round();
      final method = switch (o.paymentMethod) {
        PaymentMethod.ewallet => PaymentMethod.qr,
        null => PaymentMethod.cash,
        final m => m,
      };
      payment[method] = (payment[method] ?? 0) + orderSen - points;
      if (points > 0) payment['points'] = (payment['points'] ?? 0) + points;
    }

    List<(String, int)> sorted(Map<String, int> m) => [
      for (final e in m.entries)
        if (e.value > 0) (e.key, e.value),
    ]..sort((a, b) => b.$2.compareTo(a.$2));

    rows.sort((a, b) => b.order.paidTime.compareTo(a.order.paidTime));
    return AnalyticsReport._(
      since: since,
      days: days,
      kpis: kpisFor(current),
      previous: kpisFor(earlier),
      trend: [
        for (var d = 0; d < days; d++)
          DayPoint(
            DateTime(since.year, since.month, since.day + d),
            daySales[d],
            dayProfit[d],
            dayOrders[d],
          ),
      ],
      salesByHour: hourSales,
      ordersByHour: hourOrders,
      paymentSen: sorted(payment),
      categorySen: sorted(byCategory),
      products: byProduct.values.toList()
        ..sort((a, b) => b.salesSen.compareTo(a.salesSen)),
      preorderSen: preorderSen,
      counterSen: counterSen,
      bagsAvoided: bags,
      receiptsAvoided: receipts,
      dealUnits: deals,
      rows: rows,
    );
  }

  /// Every item sold in the period as CSV (opens in Excel or Power BI).
  String toCsv() {
    String cell(Object? v) {
      final s = '${v ?? ''}';
      return s.contains(RegExp('[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
    }

    final out = StringBuffer(
      'Date,Time,Order,Type,Customer,Product,Category,Quantity,'
      'Unit price (RM),Line total (RM),Payment,No plastic bag\n',
    );
    for (final r in rows) {
      final o = r.order;
      out.writeln(
        [
          dateFormat('yyyy-MM-dd').format(o.paidTime),
          dateFormat('HH:mm').format(o.paidTime),
          receiptNo(o.id),
          o.isPreorder ? 'Pre-order' : 'Counter',
          o.customerName ?? 'Walk-in',
          r.item.name,
          r.category,
          r.item.qty,
          (r.item.unitPriceSen / 100).toStringAsFixed(2),
          (r.item.lineTotalSen / 100).toStringAsFixed(2),
          PaymentMethod.label(o.paymentMethod),
          o.noPlasticBag ? 'Yes' : 'No',
        ].map(cell).join(','),
      );
    }
    return out.toString();
  }
}

/// One item of a collected order (a CSV row).
class AnalyticsRow {
  const AnalyticsRow(this.order, this.item, this.category);
  final Order order;
  final OrderItem item;
  final String category;
}
