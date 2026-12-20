import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/models/analytics_report.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/product.dart';

/// The Web Admin's Analytics numbers (Power BI-style page).
void main() {
  final today = DateTime(2026, 12, 20);

  Product product(String id, String category) => Product(
    barcode: id,
    name: id,
    category: category,
    priceSen: 100,
    stock: 10,
    lowStockThreshold: 2,
  );

  final products = {
    'nasi': product('nasi', 'Food'),
    'milo': product('milo', 'Drinks'),
    'pen': product('pen', 'Stationery'),
  };
  const costs = {'nasi': 200, 'milo': 100}; // the pen has no cost price

  OrderItem item(String id, int priceSen, int qty) => OrderItem(
    productId: id,
    name: id,
    unitPriceSen: priceSen,
    qty: qty,
    isSaveFood: false,
  );

  Order sold(
    String id,
    DateTime at,
    List<OrderItem> items, {
    String type = OrderType.preorder,
    String? payment = PaymentMethod.wallet,
    bool noBag = false,
    int points = 0,
  }) => Order(
    id: id,
    type: type,
    userId: type == OrderType.preorder ? 'stu1' : null,
    customerName: 'Ali',
    items: items,
    totalSen: items.fold(0, (s, i) => s + i.lineTotalSen),
    status: OrderStatus.collected,
    noPlasticBag: noBag,
    pickupCode: null,
    pointsEarned: 0,
    paymentMethod: payment,
    pointsDiscountSen: points,
    createdAt: at,
    collectedAt: at,
  );

  final orders = [
    // Today, 10 am: RM 7 nasi + RM 3 milo, no bag, RM 1 of points.
    sold(
      'a',
      DateTime(2026, 12, 20, 10),
      [item('nasi', 350, 2), item('milo', 300, 1)],
      noBag: true,
      points: 100,
    ),
    // Yesterday, 12 pm at the counter, cash: a RM 2 pen.
    sold(
      'b',
      DateTime(2026, 12, 19, 12),
      [item('pen', 200, 1)],
      type: OrderType.counter,
      payment: PaymentMethod.cash,
    ),
    // 10 days ago (the period before a 7-day view): RM 3.50 nasi.
    sold('c', DateTime(2026, 12, 10, 10), [item('nasi', 350, 1)]),
  ];

  AnalyticsReport build({OrderKind kind = OrderKind.all, String? category}) =>
      AnalyticsReport.build(
        orders: orders,
        products: products,
        costs: costs,
        today: today,
        days: 7,
        kind: kind,
        category: category,
      );

  test('KPIs of the period and the change against the one before', () {
    final r = build();
    expect(r.kpis.salesSen, 1200);
    expect(r.kpis.orders, 2);
    expect(r.kpis.basketSen, 600);
    // Profit only where there is a cost: (700 - 400) + (300 - 100).
    expect(r.kpis.profitSen, 500);
    expect(r.kpis.marginPct, 50); // 500 of the RM 10 with a cost price
    expect(r.kpis.preorderSharePct, 50);
    expect(r.previous.salesSen, 350);
    expect(changePct(r.kpis.salesSen, r.previous.salesSen), 243);
    expect(changePct(5, 0), isNull);
  });

  test('trend, busy hours, payment mix and categories', () {
    final r = build();
    expect(r.trend.length, 7);
    expect(r.trend.last.salesSen, 1000);
    expect(r.trend[5].salesSen, 200);
    expect(r.ordersByHour[10], 1);
    expect(r.ordersByHour[12], 1);
    expect(r.peakHour, 10);
    expect(r.paymentSen, [
      (PaymentMethod.wallet, 900),
      (PaymentMethod.cash, 200),
      ('points', 100),
    ]);
    expect(r.categorySen.first, ('Food', 700));
    expect(r.products.first.name, 'nasi');
    expect(r.bagsAvoided, 1);
    expect(r.receiptsAvoided, 1);
  });

  test('slicers: order type and category', () {
    final counter = build(kind: OrderKind.counter);
    expect(counter.kpis.orders, 1);
    expect(counter.kpis.salesSen, 200);

    final drinks = build(category: 'Drinks');
    expect(drinks.kpis.orders, 1);
    expect(drinks.kpis.salesSen, 300); // only the milo of order a
    expect(drinks.categorySen, [('Drinks', 300)]);
  });

  test('CSV: one row per item, quoted when needed', () {
    final csv = build().toCsv().trim().split('\n');
    expect(csv.first, startsWith('Date,Time,Order,Type,Customer,Product'));
    expect(csv.length, 1 + 3);
    expect(csv[1], contains('2026-12-20,10:00'));
    expect(csv[1], contains('Pre-order'));
  });
}
