import '../../models/order.dart';
import '../../services/order_service.dart';
import '../../services/payment_gateway.dart';
import '../view_model.dart';

/// Orders queue: live orders to pay (cash at the counter), to pack and
/// ready, and the staff actions on them (take payment, accept & pack,
/// remind, collect, reject / cancel, cancel uncollected). Orders paid in
/// the app get their money back when cancelled ([payments]).
class OrdersQueueViewModel extends ViewModel {
  OrdersQueueViewModel(this._orders, this._staffId, {PaymentGateway? payments})
    : _payments = payments {
    follow(_orders.watchQueue(), (list) => _queue = list);
  }

  final OrderService _orders;
  final PaymentGateway? _payments;
  final String _staffId;
  List<Order>? _queue;
  final _busyIds = <String>{};

  /// True while cancelling all uncollected orders.
  bool cancellingUncollected = false;

  bool get loading => _queue == null && error == null;

  /// Cash pre-orders: the student pays at the counter before packing.
  List<Order> get toPay =>
      (_queue ?? const <Order>[]).where((o) => o.needsCounterPayment).toList();

  /// Paid pre-orders waiting to be packed.
  List<Order> get pending => (_queue ?? const <Order>[])
      .where((o) => o.isPending && !o.needsCounterPayment)
      .toList();

  List<Order> get ready =>
      (_queue ?? const <Order>[]).where((o) => o.isReady).toList();

  /// Ready orders not collected before closing time.
  int get uncollectedCount => ready.where((o) => o.isUncollected()).length;

  /// Of those, the ones paid in cash at the counter: staff give the money
  /// back by hand.
  int get uncollectedPaidAtCounter =>
      ready.where((o) => o.isUncollected() && o.paidAtCounter).length;

  bool isBusy(String orderId) => _busyIds.contains(orderId);

  Future<void> _forOrder(String orderId, Future<void> Function() action) async {
    _busyIds.add(orderId);
    notify();
    try {
      await action();
    } finally {
      _busyIds.remove(orderId);
      notify();
    }
  }

  /// The student paid a cash pre-order at the counter ([paymentMethod]):
  /// it moves to "To pack". Returns the new amount instead when the prices
  /// changed (nothing paid yet: take that amount and try again).
  Future<int?> takePayment(Order o, String paymentMethod) async {
    int? changed;
    await _forOrder(o.id, () async {
      changed = await _orders.markPaidAtCounter(
        o.id,
        staffId: _staffId,
        paymentMethod: paymentMethod,
        expectedToPaySen: o.toPaySen,
      );
    });
    return changed;
  }

  /// Takes the stock off and marks the order READY (the student is told).
  Future<void> accept(Order o) =>
      _forOrder(o.id, () => _orders.acceptAndPack(o.id, staffId: _staffId));

  /// Tells the student again to come and collect the READY order.
  Future<void> remind(Order o) => _forOrder(o.id, () => _orders.remind(o.id));

  /// Handed over (and paid by [paymentMethod]): READY -> COLLECTED, green
  /// points added.
  Future<void> collect(Order o, String paymentMethod) => _forOrder(
    o.id,
    () => _orders.markCollected(
      o.id,
      staffId: _staffId,
      paymentMethod: paymentMethod,
    ),
  );

  /// Reject a pending order or cancel a ready one (stock goes back, and
  /// the money if it was paid in the app).
  Future<void> cancel(Order o) => _forOrder(o.id, () async {
    await _orders.cancelByStaff(o.id, staffId: _staffId);
    await _payments?.refundOrder(o);
  });

  /// The order behind a scanned pickup QR, or null.
  Future<Order?> findByPickupCode(String code) =>
      _orders.findByPickupCode(code);

  /// Why a scanned order cannot be collected yet (in the app language).
  String notReadyMessage(Order o) => OrderService.notReadyMessage(o);

  /// Cancels every uncollected READY order; returns how many.
  Future<int> cancelUncollected() async {
    cancellingUncollected = true;
    notify();
    try {
      final cancelled = await _orders.cancelUncollected(staffId: _staffId);
      // Every refund is tried, even if one fails.
      Object? failed;
      for (final o in cancelled) {
        try {
          await _payments?.refundOrder(o);
        } catch (e) {
          failed ??= e;
        }
      }
      if (failed != null) throw failed;
      return cancelled.length;
    } finally {
      cancellingUncollected = false;
      notify();
    }
  }
}
