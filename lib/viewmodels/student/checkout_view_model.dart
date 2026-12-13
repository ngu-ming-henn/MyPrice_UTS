import '../../core/constants.dart';
import '../../models/payment.dart';
import '../../services/order_service.dart';
import '../auth_view_model.dart';
import '../cart_view_model.dart';
import '../view_model.dart';

/// Cart & checkout: turns the cart into a pre-order (pay at the counter).
class CheckoutViewModel extends ViewModel {
  CheckoutViewModel(this._orders, this._cart, this._auth);

  final OrderService _orders;
  final CartViewModel _cart;
  final AuthViewModel _auth;

  /// How the student pays (a PaymentMethod): cash at the counter, or a
  /// card, TNG eWallet or DuitNow QR in the app.
  String payWith = PaymentMethod.cash;

  /// The saved card picked for a card payment.
  String? cardToken;

  bool get paysInApp => payWith != PaymentMethod.cash;

  void choosePayment(String method) {
    if (method == payWith) return;
    payWith = method;
    notify();
  }

  void chooseCard(String? token) {
    if (token == cardToken) return;
    cardToken = token;
    notify();
  }

  /// Places the pre-order and empties the cart. Null when there is nothing
  /// to order. `synced` is false when it was saved offline.
  /// [paid]: the payment made in the app just before (null for cash).
  Future<PlaceOrderResult?> placeOrder({PaymentReceipt? paid}) => run(() async {
    final user = _auth.user;
    if (user == null || _cart.isEmpty) return null;
    final result = await _orders.placePreorder(
      user: user,
      items: _cart.toOrderItems(),
      noPlasticBag: _cart.noPlasticBag,
      payWith: payWith,
      paid: paid,
    );
    _cart.clear();
    return result;
  });
}
