import '../../core/constants.dart';
import '../../models/order.dart';
import '../../models/payment.dart';
import '../../models/wallet.dart';
import '../../services/order_service.dart';
import '../auth_view_model.dart';
import '../cart_view_model.dart';
import '../view_model.dart';

/// Cart & checkout: turns the cart into a pre-order, paid in the app or in
/// cash at the counter before it is packed.
class CheckoutViewModel extends ViewModel {
  CheckoutViewModel(this._orders, this._cart, this._auth) {
    final uid = _auth.user?.uid;
    // Points promised to orders not collected yet are not spendable.
    if (uid != null) {
      follow(
        _orders.watchMyOrders(uid),
        (list) => _open = [
          for (final o in list)
            if (o.isPending || o.isReady) o,
        ],
      );
    }
  }

  List<Order> _open = const [];

  /// Green points not promised to an open order yet.
  int get availablePoints {
    final reserved = _open.fold(0, (total, o) => total + o.pointsUsed);
    final left = (_auth.user?.greenPoints ?? 0) - reserved;
    return left < 0 ? 0 : left;
  }

  /// Use green points on this order (100 = RM 1.00 off).
  bool usePoints = false;

  void setUsePoints(bool value) {
    usePoints = value;
    notify();
  }

  /// The points the order uses (whole hundreds, not more than it costs).
  int get pointsToUse =>
      usePoints ? usablePoints(availablePoints, _cart.totalSen) : 0;

  int get pointsDiscount => pointsDiscountSen(pointsToUse);

  /// What the student pays (the total at the normal price minus points).
  int get toPaySen => _cart.totalSen - pointsDiscount;

  /// The SmartShop wallet's balance.
  int get walletSen => _auth.user?.walletSen ?? 0;

  /// Paying from the wallet, but it does not hold enough.
  bool get walletShort =>
      payWith == PaymentMethod.wallet &&
      !walletOverLimit &&
      walletSen < toPaySen;

  /// Wallet payments are up to RM 500 (what one refund may put back).
  bool get walletOverLimit =>
      payWith == PaymentMethod.wallet && toPaySen > AppRules.walletTopUpMaxSen;

  final OrderService _orders;
  final CartViewModel _cart;
  final AuthViewModel _auth;

  /// How the student pays (a PaymentMethod): the SmartShop wallet, a card
  /// or TNG eWallet in the app, or cash at the counter before packing.
  String payWith = studentPaymentChoices.first;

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
  /// [paid]: the payment made in the app just before (null for the wallet,
  /// paid together with the order, and for cash at the counter).
  /// [pointsUsed]: the points shown when they tapped pay (it was charged
  /// with that discount); else the points now.
  Future<PlaceOrderResult?> placeOrder({
    PaymentReceipt? paid,
    int? pointsUsed,
  }) => run(() async {
    final user = _auth.user;
    if (user == null || _cart.isEmpty) return null;
    final result = await _orders.placePreorder(
      user: user,
      items: _cart.toOrderItems(),
      noPlasticBag: _cart.noPlasticBag,
      payWith: payWith,
      paid: paid,
      pointsUsed: pointsUsed ?? pointsToUse,
      fromWallet: payWith == PaymentMethod.wallet,
    );
    usePoints = false;
    _cart.clear();
    return result;
  });
}
