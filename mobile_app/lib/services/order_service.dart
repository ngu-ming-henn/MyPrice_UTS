// cloud_firestore has its own `Order` (index definitions); ours is the model.
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../core/constants.dart';
import '../core/utils/codes.dart';
import '../core/utils/errors.dart';
import '../core/utils/firestore_helpers.dart';
import '../core/utils/format.dart';
import '../core/utils/points.dart';
import '../l10n/strings.dart';
import '../models/app_user.dart';
import '../models/order.dart';
import '../models/payment.dart';
import '../models/product.dart';
import '../models/stock_movement.dart';
import '../models/wallet.dart';

/// Result of placing a pre-order: [synced] is false when the order was
/// saved offline and will be sent when the connection returns.
typedef PlaceOrderResult = ({String orderId, bool synced});

class OrderService {
  OrderService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('orders');
  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');
  CollectionReference<Map<String, dynamic>> get _movements =>
      _db.collection('stock_movements');

  // ---------------------------------------------------------------- reading

  Stream<Order?> watchOrder(String id) => _orders
      .doc(id)
      .snapshots()
      .map((d) => d.exists ? Order.fromDoc(d) : null);

  /// Student "My Orders". Must filter by userId or the rules reject it.
  /// Sorted on the phone, so no composite index is needed.
  Stream<List<Order>> watchMyOrders(String uid) => _orders
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map(
        (s) =>
            s.docs.map(Order.fromDoc).toList()
              ..sort((a, b) => b.sortTime.compareTo(a.sortTime)),
      );

  /// Staff queue: pre-orders waiting to be packed or collected, oldest first.
  Stream<List<Order>> watchQueue() => _orders
      .where('status', whereIn: [OrderStatus.pending, OrderStatus.ready])
      .snapshots()
      .map(
        (s) =>
            s.docs.map(Order.fromDoc).toList()
              ..sort((a, b) => a.sortTime.compareTo(b.sortTime)),
      );

  /// Orders created since [since], for the dashboard and reports.
  Stream<List<Order>> watchOrdersSince(DateTime since) => _orders
      .where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .snapshots()
      .map((s) => s.docs.map(Order.fromDoc).toList());

  /// Orders paid (collected) since [since]: the money taken, for the day's
  /// closing and the Money screen.
  Stream<List<Order>> watchCollectedSince(DateTime since) => _orders
      .where('collectedAt', isGreaterThanOrEqualTo: Timestamp.fromDate(since))
      .snapshots()
      .map((s) => s.docs.map(Order.fromDoc).toList());

  Future<Order?> findByPickupCode(String code) async {
    final snap = await _orders
        .where('pickupCode', isEqualTo: code.trim().toUpperCase())
        .limit(5)
        .get();
    final orders = snap.docs.map(Order.fromDoc).toList();
    if (orders.isEmpty) return null;
    // A code is unique in practice; prefer the one that is still active.
    return orders.firstWhere(
      (o) => o.isReady || o.isPending,
      orElse: () => orders.first,
    );
  }

  // ------------------------------------------------------------- pre-orders

  /// Student places a pre-order. Stock is NOT deducted yet; that happens
  /// when staff tap "Accept & pack". [pointsUsed] green points come off
  /// the price (100 = RM 1.00; taken when it is collected). It is paid
  /// before it is packed: in the app already ([paid]), from the wallet now
  /// ([fromWallet], online), or in cash at the counter first ([payWith]
  /// cash: it waits in "To pay", see [markPaidAtCounter]).
  Future<PlaceOrderResult> placePreorder({
    required AppUser user,
    required List<OrderItem> items,
    required bool noPlasticBag,
    String payWith = PaymentMethod.cash,
    PaymentReceipt? paid,
    int pointsUsed = 0,
    bool fromWallet = false,
  }) async {
    if (items.isEmpty) throw const AppException('Your cart is empty.');
    if (paid == null && !fromWallet && payWith != PaymentMethod.cash) {
      throw const AppException('Pay for the order first.');
    }
    final ref = _orders.doc();
    final total = totalOf(items);
    final discount = pointsDiscountSen(pointsUsed).clamp(0, total);
    final toPay = total - discount;
    final order = {
      'type': OrderType.preorder,
      'userId': user.uid,
      'customerName': user.name,
      'items': [for (final i in items) i.toMap()],
      'totalSen': total,
      'status': OrderStatus.pending,
      'noPlasticBag': noPlasticBag,
      // How they pay (staff see it in the queue).
      'payWith': fromWallet ? PaymentMethod.wallet : paid?.method ?? payWith,
      if (pointsUsed > 0) ...{
        'pointsUsed': pointsUsed,
        'pointsDiscountSen': discount,
      },
      'pickupCode': generatePickupCode(),
      'pointsEarned': calculateGreenPoints(
        noPlasticBag: noPlasticBag,
        saveFoodItemCount: saveFoodCountOf(items),
      ),
      'handledBy': null,
      'createdAt': FieldValue.serverTimestamp(),
      'readyAt': null,
      'collectedAt': null,
    };
    if (fromWallet) {
      // Up to what one refund may put back (see the security rules), so a
      // cancelled order's money can always go back to the wallet.
      if (toPay > AppRules.walletTopUpMaxSen) {
        throw AppException(
          'Wallet payments are up to {max}. Pick another way to pay.',
          {'max': formatRM(AppRules.walletTopUpMaxSen)},
        );
      }
      // Paid from the wallet now, in one step with the order.
      await _payFromWallet(ref, user.uid, toPay, {
        ...order,
        'paidInApp': true,
        'paymentMethod': PaymentMethod.wallet,
        'paymentRef': 'wallet',
        'paymentLabel': 'SmartShop wallet',
        'paidSen': toPay,
        'paidAt': FieldValue.serverTimestamp(),
      });
      return (orderId: ref.id, synced: true);
    }
    final write = ref.set({
      ...order,
      // Paid in the app already: staff only hand the items over.
      if (paid != null) ...{
        'paidInApp': true,
        'paymentMethod': paid.method,
        'paymentRef': paid.reference,
        'paymentLabel': paid.label,
        'paidSen': toPay,
        'paidAt': Timestamp.fromDate(paid.paidAt),
      },
    });
    final synced = await waitForSync(
      write,
      timeout: const Duration(seconds: 8),
    );
    return (orderId: ref.id, synced: synced);
  }

  /// Takes [amountSen] from [uid]'s wallet and writes [order], together.
  Future<void> _payFromWallet(
    DocumentReference<Map<String, dynamic>> ref,
    String uid,
    int amountSen,
    Map<String, dynamic> order,
  ) => _db.runTransaction((tx) async {
    final userRef = _db.collection('users').doc(uid);
    final user = (await tx.get(userRef)).data() ?? const <String, dynamic>{};
    final balance = readInt(user['walletSen']);
    if (balance < amountSen) {
      throw AppException(
        'Your wallet has {balance}. Top it up, or pick another way to pay.',
        {'balance': formatRM(balance)},
      );
    }
    tx.set(ref, order);
    tx.update(userRef, {
      'walletSen': balance - amountSen,
      'walletMoves': withMove(
        user['walletMoves'],
        WalletMove(
          kind: WalletMoveKind.pay,
          amountSen: -amountSen,
          label: 'Order {no}',
          at: DateTime.now(),
          orderId: ref.id,
        ),
      ),
    });
  });

  /// A cancelled order paid from the wallet: the money goes back to it,
  /// inside the cancelling transaction (call before its writes).
  Future<void Function()> _refundToWallet(Transaction tx, Order order) async {
    if (!order.paidInApp || !order.paidFromWallet || order.userId == null) {
      return () {};
    }
    final userRef = _db.collection('users').doc(order.userId);
    final user = (await tx.get(userRef)).data() ?? const <String, dynamic>{};
    final amount = order.paidSen ?? order.toPaySen;
    return () => tx.update(userRef, {
      'walletSen': readInt(user['walletSen']) + amount,
      'walletMoves': withMove(
        user['walletMoves'],
        WalletMove(
          kind: WalletMoveKind.refund,
          amountSen: amount,
          label: 'Refund · order {no}',
          at: DateTime.now(),
          orderId: order.id,
        ),
      ),
    });
  }

  /// Staff took the money for a cash pre-order at the counter
  /// ([paymentMethod]): it moves from "To pay" to "To pack". Prices and
  /// points are recalculated from the current product data first, because
  /// the app total from the student is never trusted; green points never
  /// take off more than the new total. If that changes what the student
  /// pays from [expectedToPaySen] (what staff were shown), the new prices
  /// are saved but the order stays unpaid, and the new amount is returned
  /// so staff can take that instead. Null: paid.
  Future<int?> markPaidAtCounter(
    String orderId, {
    required String staffId,
    required String paymentMethod,
    required int expectedToPaySen,
  }) async {
    final orderRef = _orders.doc(orderId);
    return _db.runTransaction<int?>((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) throw const AppException('Order not found.');
      final order = Order.fromDoc(snap);
      if (!order.needsCounterPayment) {
        throw AppException(
          order.isPaid
              ? 'This order is paid already.'
              : 'This order is already {status}.',
          {'status': AppStrings.tr(order.status)},
        );
      }
      final products = await _readProducts(tx, order.items);
      final items = [
        for (final item in order.items)
          _priceItem(products[item.productId]!, item.qty),
      ];
      final total = totalOf(items);
      final points = usablePoints(order.pointsUsed, total);
      final toPay = total - pointsDiscountSen(points);
      final priced = {
        'items': [for (final i in items) i.toMap()],
        'totalSen': total,
        if (order.pointsUsed > 0) ...{
          'pointsUsed': points,
          'pointsDiscountSen': pointsDiscountSen(points),
        },
        'pointsEarned': calculateGreenPoints(
          noPlasticBag: order.noPlasticBag,
          saveFoodItemCount: saveFoodCountOf(items),
        ),
      };
      if (toPay != expectedToPaySen) {
        tx.update(orderRef, priced);
        return toPay;
      }
      tx.update(orderRef, {
        ...priced,
        'paidAtCounter': true,
        'paymentMethod': paymentMethod,
        'paidSen': toPay,
        'paidAt': FieldValue.serverTimestamp(),
        'handledBy': staffId,
      });
      return null;
    });
  }

  /// Staff: deducts stock for every item inside one transaction and marks
  /// the order READY. Only a paid order is packed (in the app, or at the
  /// counter first); it keeps the price it was paid at.
  Future<void> acceptAndPack(String orderId, {required String staffId}) async {
    final orderRef = _orders.doc(orderId);
    await _db.runTransaction((tx) async {
      final orderSnap = await tx.get(orderRef);
      if (!orderSnap.exists) throw const AppException('Order not found.');
      final order = Order.fromDoc(orderSnap);
      if (!order.isPending) {
        throw AppException('This order is already {status}.', {
          'status': AppStrings.tr(order.status),
        });
      }
      if (!order.isPaid) {
        throw const AppException(
          'Not paid yet. Take the payment at the counter first.',
        );
      }

      final products = await _readProducts(tx, order.items);
      _checkStock(products, order.items);

      final items = order.items;
      final total = totalOf(items);
      final points = usablePoints(order.pointsUsed, total);
      _deductStock(
        tx,
        products,
        order.items,
        staffId: staffId,
        type: MovementType.order,
        orderId: orderId,
      );

      tx.update(orderRef, {
        'status': OrderStatus.ready,
        'items': [for (final i in items) i.toMap()],
        'totalSen': total,
        if (order.pointsUsed > 0) ...{
          'pointsUsed': points,
          'pointsDiscountSen': pointsDiscountSen(points),
        },
        'pointsEarned': calculateGreenPoints(
          noPlasticBag: order.noPlasticBag,
          saveFoodItemCount: saveFoodCountOf(items),
        ),
        'handledBy': staffId,
        'readyAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Staff scanned the pickup QR and took the money ([paymentMethod]):
  /// READY -> COLLECTED, green points added.
  Future<void> markCollected(
    String orderId, {
    required String staffId,
    required String paymentMethod,
  }) async {
    final orderRef = _orders.doc(orderId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) throw const AppException('Order not found.');
      final order = Order.fromDoc(snap);
      if (!order.isReady) throw AppException(notReadyMessage(order));
      if (order.userId == staffId) {
        throw const AppException(
          'This is your own order. Ask another staff member to hand it over.',
        );
      }
      // Green points: the ones earned in, the ones spent on it out (never
      // below zero).
      final userRef = order.userId == null
          ? null
          : _db.collection('users').doc(order.userId);
      final points = userRef != null && order.pointsUsed > 0
          ? readInt((await tx.get(userRef)).data()?['greenPoints'])
          : null;
      tx.update(orderRef, {
        'status': OrderStatus.collected,
        'paymentMethod': paymentMethod,
        'handledBy': staffId,
        'collectedAt': FieldValue.serverTimestamp(),
      });
      if (userRef != null && points != null) {
        final after = points + order.pointsEarned - order.pointsUsed;
        tx.update(userRef, {'greenPoints': after < 0 ? 0 : after});
      } else if (userRef != null && order.pointsEarned > 0) {
        tx.update(userRef, {
          'greenPoints': FieldValue.increment(order.pointsEarned),
        });
      }
    });
  }

  /// Student cancels their own PENDING order (only `status` may change,
  /// see the security rules).
  Future<void> cancelPending(String orderId) => _db.runTransaction((tx) async {
    final ref = _orders.doc(orderId);
    final snap = await tx.get(ref);
    if (!snap.exists) throw const AppException('Order not found.');
    final order = Order.fromDoc(snap);
    if (!order.isPending) {
      throw AppException('This order is already {status}.', {
        'status': AppStrings.tr(order.status),
      });
    }
    // Money taken at the counter goes back by hand.
    if (order.paidAtCounter) {
      throw const AppException(
        'You paid at the counter. Ask the staff there to cancel it and give '
        'your money back.',
      );
    }
    // Paid from the wallet: the money goes back to it.
    final refund = await _refundToWallet(tx, order);
    tx.update(ref, {'status': OrderStatus.cancelled});
    refund();
  });

  /// Staff tap "Remind" on a READY order: the student's app shows a
  /// "come and collect" notification (see NotificationWatcher).
  Future<void> remind(String orderId) =>
      _orders.doc(orderId).update({'remindedAt': FieldValue.serverTimestamp()});

  /// TC19: shown when staff scan a pickup QR that is not READY.
  static String notReadyMessage(Order order) => order.needsCounterPayment
      ? AppStrings.tr('Not paid yet. Take the payment at the counter first.')
      : order.isPending
      ? AppStrings.tr('Order not ready for pickup. Tap "Accept & pack" first.')
      : AppStrings.tr('Order not ready for pickup (already {status}).', {
          'status': AppStrings.tr(order.status),
        });

  /// S6: staff tap "Cancel uncollected" when the koperasi closes. Every
  /// READY order past the pickup window is cancelled and its stock restored.
  /// Returns the orders that were cancelled.
  Future<List<Order>> cancelUncollected({required String staffId}) async {
    final snap = await _orders
        .where('status', isEqualTo: OrderStatus.ready)
        .get();
    final cancelled = <Order>[];
    for (final order in snap.docs.map(Order.fromDoc)) {
      if (!order.isUncollected()) continue;
      try {
        await cancelByStaff(
          order.id,
          staffId: staffId,
          reason: CancelReason.notCollected,
        );
        cancelled.add(order);
      } on AppException {
        // Collected or cancelled at the same moment: nothing to do.
      }
    }
    return cancelled;
  }

  /// Staff cancel/reject. If stock was already deducted (READY), it is
  /// restored with `order_cancel` movements.
  Future<void> cancelByStaff(
    String orderId, {
    required String staffId,
    String? reason,
  }) async {
    final orderRef = _orders.doc(orderId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(orderRef);
      if (!snap.exists) throw const AppException('Order not found.');
      final order = Order.fromDoc(snap);
      if (order.isCollected || order.isCancelled) {
        throw AppException('This order is already {status}.', {
          'status': AppStrings.tr(order.status),
        });
      }
      // Paid from the wallet: the money goes back to it.
      final refund = await _refundToWallet(tx, order);
      if (order.isReady) {
        final qty = _qtyByProduct(order.items);
        final refs = {for (final id in qty.keys) id: _products.doc(id)};
        final snaps = {
          for (final e in refs.entries) e.key: await tx.get(e.value),
        };
        for (final e in qty.entries) {
          final productSnap = snaps[e.key]!;
          if (!productSnap.exists) {
            continue; // product deleted: nothing to restore
          }
          final current = readInt(productSnap.data()!['stock']);
          tx.update(refs[e.key]!, {
            'stock': current + e.value,
            // Counted as sold at "Accept & pack"; it never left the shop.
            'soldCount': FieldValue.increment(-e.value),
            'updatedAt': FieldValue.serverTimestamp(),
          });
          tx.set(
            _movements.doc(),
            StockMovement.newMap(
              productId: e.key,
              productName: productSnap.data()!['name'] as String? ?? e.key,
              type: MovementType.orderCancel,
              quantity: e.value,
              source: MovementSource.order,
              byUserId: staffId,
              stockAfter: current + e.value,
              orderId: orderId,
            ),
          );
        }
      }
      tx.update(orderRef, {
        'status': OrderStatus.cancelled,
        'handledBy': staffId,
        'cancelReason': ?reason,
      });
      refund();
    });
  }

  // ----------------------------------------------------------- counter sale

  /// Walk-in sale: stock is deducted in a transaction and the order is
  /// saved as 'counter' / 'collected' (= digital receipt). If the student's
  /// member QR was scanned, the receipt and points go to them.
  Future<String> counterSale({
    required List<OrderItem> requested,
    required String staffId,
    required bool noPlasticBag,
    required String paymentMethod,
    AppUser? member,
  }) async {
    if (requested.isEmpty) throw const AppException('No items scanned.');
    if (member != null && member.uid == staffId) {
      throw const AppException(
        'This is your own member QR. Ask another staff member to serve you.',
      );
    }
    final orderRef = _orders.doc();
    await _db.runTransaction((tx) async {
      final products = await _readProducts(tx, requested);
      _checkStock(products, requested);
      final items = [
        for (final r in requested) _priceItem(products[r.productId]!, r.qty),
      ];
      _deductStock(
        tx,
        products,
        requested,
        staffId: staffId,
        type: MovementType.sale,
        orderId: orderRef.id,
      );

      final points = member == null
          ? 0
          : calculateGreenPoints(
              noPlasticBag: noPlasticBag,
              saveFoodItemCount: saveFoodCountOf(items),
            );
      tx.set(orderRef, {
        'type': OrderType.counter,
        'userId': member?.uid,
        'customerName': member?.name,
        'items': [for (final i in items) i.toMap()],
        'totalSen': totalOf(items),
        'status': OrderStatus.collected,
        'noPlasticBag': noPlasticBag,
        'pickupCode': null,
        'pointsEarned': points,
        'paymentMethod': paymentMethod,
        'handledBy': staffId,
        'createdAt': FieldValue.serverTimestamp(),
        'readyAt': null,
        'collectedAt': FieldValue.serverTimestamp(),
      });
      if (member != null && points > 0) {
        tx.update(_db.collection('users').doc(member.uid), {
          'greenPoints': FieldValue.increment(points),
        });
      }
    });
    return orderRef.id;
  }

  // ---------------------------------------------------------------- helpers

  Map<String, int> _qtyByProduct(List<OrderItem> items) {
    final qty = <String, int>{};
    for (final i in items) {
      qty[i.productId] = (qty[i.productId] ?? 0) + i.qty;
    }
    return qty;
  }

  /// Transactions must do all reads before any write.
  Future<Map<String, Product>> _readProducts(
    Transaction tx,
    List<OrderItem> items,
  ) async {
    final result = <String, Product>{};
    for (final id in _qtyByProduct(items).keys) {
      final snap = await tx.get(_products.doc(id));
      if (!snap.exists) {
        final name = items.firstWhere((i) => i.productId == id).name;
        throw AppException('{name} is no longer sold.', {'name': name});
      }
      result[id] = Product.fromDoc(snap);
    }
    return result;
  }

  void _checkStock(Map<String, Product> products, List<OrderItem> items) {
    for (final e in _qtyByProduct(items).entries) {
      final p = products[e.key]!;
      if (!p.isActive) {
        throw AppException('{name} is not available.', {'name': p.name});
      }
      if (p.stock < e.value) {
        throw p.stock <= 0
            ? AppException('{name} is out of stock.', {'name': p.name})
            : AppException('Not enough stock for {name} (only {left} left).', {
                'name': p.name,
                'left': p.stock,
              });
      }
    }
  }

  OrderItem _priceItem(Product p, int qty) => OrderItem(
    productId: p.barcode,
    name: p.name,
    unitPriceSen: p.effectivePriceSen,
    qty: qty,
    isSaveFood: p.isOnSaveFood,
  );

  void _deductStock(
    Transaction tx,
    Map<String, Product> products,
    List<OrderItem> items, {
    required String staffId,
    required String type,
    required String orderId,
  }) {
    for (final e in _qtyByProduct(items).entries) {
      final p = products[e.key]!;
      final after = p.stock - e.value;
      tx.update(_products.doc(e.key), {
        'stock': after,
        // Real sales: the AI Budget Planner's popularity score
        'soldCount': FieldValue.increment(e.value),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      tx.set(
        _movements.doc(),
        StockMovement.newMap(
          productId: p.barcode,
          productName: p.name,
          type: type,
          quantity: -e.value,
          source: type == MovementType.sale
              ? MovementSource.barcode
              : MovementSource.order,
          byUserId: staffId,
          stockAfter: after,
          orderId: orderId,
        ),
      );
    }
  }
}
