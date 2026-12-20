import 'dart:async';

import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/models/analytics_report.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/viewmodels/view_model.dart';

/// Web admin Analytics (Power BI style): the collected orders of the chosen
/// period and the one before it (live), the products (for categories) and
/// the cost prices, turned into an [AnalyticsReport] by the slicers.
class AdminAnalyticsViewModel extends ViewModel {
  AdminAnalyticsViewModel(
    this._orders,
    ProductService products, {
    DateTime? now,
  }) : _now = now {
    follow(products.watchAllProducts(), (list) {
      _products = {for (final p in list) p.barcode: p};
      _rebuild();
    });
    follow(products.watchCostPrices(), (map) {
      _costs = map;
      _rebuild();
    });
    _subscribe();
  }

  final OrderService _orders;
  final DateTime? _now;
  StreamSubscription<List<Order>>? _orderSub;
  List<Order>? _orderList;
  Map<String, Product>? _products;
  Map<String, int>? _costs;

  /// The slicers.
  int days = 30;
  OrderKind kind = OrderKind.all;
  String? category;

  AnalyticsReport? report;

  /// A new period is loading (the old report stays, dimmed).
  bool refreshing = false;

  bool get loading => report == null && error == null;

  DateTime get _today => dateOnly(_now ?? DateTime.now());

  /// Categories that have products, for the category slicer.
  List<String> get categories =>
      ({for (final p in (_products ?? const {}).values) p.category}.toList()
        ..sort());

  void showDays(int value) {
    if (value == days) return;
    days = value;
    refreshing = true;
    _subscribe();
    notify();
  }

  void showKind(OrderKind value) {
    kind = value;
    _rebuild();
  }

  void showCategory(String? value) {
    category = value;
    _rebuild();
  }

  /// The period and the one before it, for the comparison.
  void _subscribe() {
    _orderSub?.cancel();
    final t = _today;
    _orderSub = _orders
        .watchCollectedSince(DateTime(t.year, t.month, t.day - 2 * days + 1))
        .listen((list) {
          _orderList = list;
          _rebuild();
        }, onError: _failed);
  }

  void _rebuild() {
    if (_orderList == null || _products == null || _costs == null) return;
    report = AnalyticsReport.build(
      orders: _orderList!,
      products: _products!,
      costs: _costs!,
      today: _today,
      days: days,
      kind: kind,
      category: category,
    );
    refreshing = false;
    error = null;
    notify();
  }

  void _failed(Object e) {
    error = e;
    notify();
  }

  /// The CSV of the current report and a file name for it.
  ({String name, String csv})? get csv {
    final r = report;
    if (r == null) return null;
    final from = dateFormat('yyyyMMdd').format(r.since);
    return (name: 'smartshop_sales_${from}_${r.days}d.csv', csv: r.toCsv());
  }

  @override
  void dispose() {
    _orderSub?.cancel();
    super.dispose();
  }
}
