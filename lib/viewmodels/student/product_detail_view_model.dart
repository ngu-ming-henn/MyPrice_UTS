import '../../models/product.dart';
import '../../models/product_photo.dart';
import '../../services/product_service.dart';
import '../cart_view_model.dart';
import '../view_model.dart';

/// One product: live price and stock, the owner's photos of its sides,
/// the quantity picked, add to cart. [shown]: the product as the card that
/// opened the page showed it, drawn at once until the live one arrives.
class ProductDetailViewModel extends ViewModel {
  ProductDetailViewModel(
    ProductService products,
    this._cart,
    this.code, {
    Product? shown,
  }) {
    if (shown != null && shown.barcode == code) {
      _product = shown;
      _loaded = true;
    }
    follow(products.watchProduct(code), (p) {
      _product = p;
      _loaded = true;
      // Only products with photos have a photos document to read.
      if (!_followingPhotos && (p?.photoSides.isNotEmpty ?? false)) {
        _followingPhotos = true;
        follow(products.watchSidePhotos(code), (photos) => sides = photos);
      }
    });
  }

  bool _followingPhotos = false;

  /// The owner's photos by side, front first (empty: none).
  Map<String, CutoutPhoto> sides = const {};

  final CartViewModel _cart;
  final String code;
  Product? _product;
  bool _loaded = false;

  bool get loading => !_loaded && error == null;

  /// Null when it does not exist or staff hid it.
  Product? get product => _product?.isActive == true ? _product : null;

  int qty = 1;

  void setQty(int value) {
    qty = value;
    notify();
  }

  /// Adds [qty] to the cart. Returns how many were added, or 0 when the
  /// cart already holds all the stock.
  int addToCart() {
    final added = qty;
    if (product == null || !_cart.add(product!, qty: added)) return 0;
    qty = 1;
    notify();
    return added;
  }
}
