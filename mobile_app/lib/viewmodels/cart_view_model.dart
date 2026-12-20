import 'package:flutter/foundation.dart';

import '../core/utils/points.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../services/cart_store.dart';
import '../services/product_service.dart';

class CartLine {
  CartLine(this.product, this.qty);

  Product product;
  int qty;

  int get unitPriceSen => product.effectivePriceSen;
  int get lineTotalSen => unitPriceSen * qty;
  bool get isSaveFood => product.isOnSaveFood;

  OrderItem toOrderItem() => OrderItem(
    productId: product.barcode,
    name: product.name,
    unitPriceSen: unitPriceSen,
    qty: qty,
    isSaveFood: isSaveFood,
  );
}

/// The student's cart. Staff "Counter Sale" uses its own instance.
///
/// With a [CartStore] every change is also saved on the phone, so the cart
/// is still there when Android closed the app in the background; after
/// login [restoreFor] brings it back with fresh prices from [ProductService].
class CartViewModel extends ChangeNotifier {
  CartViewModel({this._store, this._products});

  final CartStore? _store;
  final ProductService? _products;

  /// Whose cart is saved on the phone (null: not saved).
  String? _uid;
  bool _restoring = false;

  final Map<String, CartLine> _lines = {};

  /// On by default: a gentle nudge towards the greener choice.
  bool _noPlasticBag = true;

  List<CartLine> get lines => List.unmodifiable(_lines.values);
  bool get isEmpty => _lines.isEmpty;
  bool get noPlasticBag => _noPlasticBag;

  int get itemCount => _lines.values.fold(0, (sum, l) => sum + l.qty);
  int get totalSen => _lines.values.fold(0, (sum, l) => sum + l.lineTotalSen);
  int get saveFoodItemCount =>
      _lines.values.where((l) => l.isSaveFood).fold(0, (sum, l) => sum + l.qty);
  int get saveFoodSavingsSen => _lines.values.fold(
    0,
    (sum, l) => sum + l.product.saveFoodSavingSen * l.qty,
  );

  int get pointsPreview => calculateGreenPoints(
    noPlasticBag: _noPlasticBag,
    saveFoodItemCount: saveFoodItemCount,
  );

  List<OrderItem> toOrderItems() => [
    for (final l in _lines.values) l.toOrderItem(),
  ];

  int qtyOf(String productId) => _lines[productId]?.qty ?? 0;

  /// Adds [qty] units, never more than the stock shown.
  /// Returns false if nothing could be added.
  bool add(Product product, {int qty = 1}) {
    final line = _lines[product.barcode];
    final current = line?.qty ?? 0;
    final next = (current + qty).clamp(0, product.stock);
    if (next <= current) return false;
    if (line == null) {
      _lines[product.barcode] = CartLine(product, next);
    } else {
      line
        ..product = product
        ..qty = next;
    }
    notifyListeners();
    return true;
  }

  void setQty(String productId, int qty) {
    final line = _lines[productId];
    if (line == null) return;
    if (qty <= 0) {
      _lines.remove(productId);
    } else {
      line.qty = qty.clamp(1, line.product.stock < 1 ? 1 : line.product.stock);
    }
    notifyListeners();
  }

  void remove(String productId) {
    if (_lines.remove(productId) != null) notifyListeners();
  }

  void setNoPlasticBag(bool value) {
    _noPlasticBag = value;
    notifyListeners();
  }

  void clear() {
    final hadLines = _lines.isNotEmpty;
    _lines.clear();
    _noPlasticBag = true;
    if (hadLines) {
      notifyListeners();
    } else {
      _save(); // the phone may still have the old cart
    }
  }

  /// Every change is saved on the phone too.
  @override
  void notifyListeners() {
    _save();
    super.notifyListeners();
  }

  void _save() {
    final store = _store;
    final uid = _uid;
    if (store == null || uid == null || _restoring) return;
    store
        .save((
          uid: uid,
          lines: {for (final l in _lines.values) l.product.barcode: l.qty},
          noPlasticBag: _noPlasticBag,
        ))
        .catchError((Object e) => debugPrint('Could not save the cart: $e'));
  }

  /// After login: brings back this user's cart from the phone, with fresh
  /// prices and stock (never more than the stock now). Products no longer
  /// sold are left out; someone else's saved cart is thrown away.
  Future<void> restoreFor(String uid) async {
    final store = _store;
    final products = _products;
    if (store == null || products == null || _uid == uid) return;
    _uid = uid;
    SavedCart? saved;
    try {
      saved = await store.load();
    } catch (e) {
      debugPrint('Could not read the saved cart: $e');
    }
    if (saved == null || saved.uid != uid) {
      _save(); // from now on the phone keeps this user's cart
      return;
    }
    _restoring = true;
    try {
      for (final MapEntry(key: code, value: qty) in saved.lines.entries) {
        try {
          final product = await products.findByBarcode(code);
          if (product != null && product.isActive) add(product, qty: qty);
        } catch (e) {
          debugPrint('Could not bring back $code: $e');
        }
      }
      _noPlasticBag = saved.noPlasticBag;
    } finally {
      _restoring = false;
    }
    notifyListeners(); // saves the cart as it is now
  }

  /// Signed out: the cart is emptied here and on the phone, so the next
  /// person on this phone does not see it.
  void forgetUser() {
    _uid = null;
    _store?.clear().catchError(
      (Object e) => debugPrint('Could not clear the saved cart: $e'),
    );
    if (_lines.isEmpty && _noPlasticBag) return;
    _lines.clear();
    _noPlasticBag = true;
    super.notifyListeners();
  }
}
