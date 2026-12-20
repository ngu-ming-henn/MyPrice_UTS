import '../../models/campus_calendar.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../services/order_service.dart';
import '../../services/product_service.dart';
import '../view_model.dart';

/// Morning, afternoon or evening: the Home greeting and the meal the AI
/// suggests.
enum DayPart { morning, afternoon, evening }

DayPart dayPartOf(DateTime time) => time.hour < 11
    ? DayPart.morning
    : time.hour < 17
    ? DayPart.afternoon
    : DayPart.evening;

/// Home: live products (Save Food deals, popular, the Hot Deal advert) and
/// the student's orders that are ready for pickup.
class HomeViewModel extends ViewModel {
  HomeViewModel(
    ProductService products,
    OrderService orders,
    String uid, {
    DateTime? now,
  }) : _now = now {
    follow(products.watchActiveProducts(), (list) => _products = list);
    follow(orders.watchMyOrders(uid), (list) => _orders = list);
  }

  final DateTime? _now;
  List<Product>? _products;
  List<Order> _orders = const [];

  DayPart get dayPart => dayPartOf(_now ?? DateTime.now());

  /// Null while loading.
  List<Product>? get products => _products;

  /// Save Food items in stock, the ones expiring first at the front.
  List<Product> get deals =>
      (_products ?? const <Product>[])
          .where((p) => p.isOnSaveFood && !p.isOutOfStock)
          .toList()
        ..sort(
          (a, b) => (a.expiryDate ?? DateTime(9999)).compareTo(
            b.expiryDate ?? DateTime(9999),
          ),
        );

  /// In stock, best sellers first.
  List<Product> get popular =>
      (_products ?? const <Product>[]).where((p) => !p.isOutOfStock).toList()
        ..sort((a, b) {
          final bySold = b.soldCount.compareTo(a.soldCount);
          return bySold != 0 ? bySold : a.name.compareTo(b.name);
        });

  /// The picture on each category's circle: its most popular product that
  /// has a photo (none: the category's emoji).
  Map<String, Product> get categoryCovers {
    final covers = <String, Product>{};
    for (final p in popular) {
      if (p.thumb != null || p.imageUrl != null) {
        covers.putIfAbsent(p.category, () => p);
      }
    }
    return covers;
  }

  /// Deals on now for each occasion (the season banner's "specials").
  Map<Occasion, int> get occasionDeals {
    final counts = <Occasion, int>{};
    for (final p in _products ?? const <Product>[]) {
      final o = Occasion.byId(p.dealOccasion);
      if (o != null && p.isOnSaveFood && !p.isOutOfStock) {
        counts[o] = (counts[o] ?? 0) + 1;
      }
    }
    return counts;
  }

  /// What the Top Pick card cycles through: best sellers (the deals have
  /// their own row, so they are not shown twice).
  List<Product> get featured =>
      popular.where((p) => !p.isOnSaveFood).take(6).toList();

  /// Ready orders the student swiped away (until the app is closed).
  static final _hiddenReady = <String>{};

  /// Orders ready for pickup (the banner), minus the ones swiped away.
  List<Order> get readyOrders =>
      _orders.where((o) => o.isReady && !_hiddenReady.contains(o.id)).toList();

  void hideReady(String orderId) {
    _hiddenReady.add(orderId);
    notify();
  }

  /// What to suggest while [typed] is being typed in the search box: names
  /// starting with it first, then a word starting with it, then the rest
  /// that contain it. In-stock items before sold-out ones.
  List<Product> suggestions(String typed, {int max = 6}) {
    final q = typed.trim().toLowerCase();
    if (q.isEmpty) return const [];
    int rank(Product p) {
      final name = p.name.toLowerCase();
      if (name.startsWith(q)) return 0;
      if (name.split(RegExp(r'[\s(/-]+')).any((w) => w.startsWith(q))) {
        return 1;
      }
      return name.contains(q) ? 2 : 9;
    }

    final hits =
        [
          for (final p in _products ?? const <Product>[])
            if (rank(p) < 9) p,
        ]..sort((a, b) {
          final byRank = rank(a).compareTo(rank(b));
          if (byRank != 0) return byRank;
          final byStock = (a.isOutOfStock ? 1 : 0).compareTo(
            b.isOutOfStock ? 1 : 0,
          );
          return byStock != 0 ? byStock : a.name.compareTo(b.name);
        });
    return hits.take(max).toList();
  }
}
