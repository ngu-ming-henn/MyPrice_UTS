import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/utils/firestore_helpers.dart';

/// One line in `orders/{id}.items`.
class OrderItem {
  const OrderItem({
    required this.productId,
    required this.name,
    required this.unitPriceSen,
    required this.qty,
    required this.isSaveFood,
  });

  final String productId;
  final String name;
  final int unitPriceSen;
  final int qty;
  final bool isSaveFood;

  int get lineTotalSen => unitPriceSen * qty;

  factory OrderItem.fromMap(Map<String, dynamic> m) => OrderItem(
    productId: m['productId'] as String? ?? '',
    name: m['name'] as String? ?? '',
    unitPriceSen: readInt(m['unitPriceSen']),
    qty: readInt(m['qty'], 1),
    isSaveFood: m['isSaveFood'] as bool? ?? false,
  );

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'name': name,
    'unitPriceSen': unitPriceSen,
    'qty': qty,
    'isSaveFood': isSaveFood,
  };
}

int totalOf(Iterable<OrderItem> items) =>
    items.fold(0, (total, i) => total + i.lineTotalSen);

int saveFoodCountOf(Iterable<OrderItem> items) =>
    items.where((i) => i.isSaveFood).fold(0, (total, i) => total + i.qty);

/// A document in `orders/{orderId}`: a pre-order or a counter sale.
/// A collected order is the digital receipt.
class Order {
  const Order({
    required this.id,
    required this.type,
    required this.userId,
    required this.customerName,
    required this.items,
    required this.totalSen,
    required this.status,
    required this.noPlasticBag,
    required this.pickupCode,
    required this.pointsEarned,
    this.paymentMethod,
    this.payWith,
    this.paidInApp = false,
    this.paidAtCounter = false,
    this.paymentRef,
    this.paymentLabel,
    this.pointsUsed = 0,
    this.pointsDiscountSen = 0,
    this.paidSen,
    this.handledBy,
    this.cancelReason,
    this.createdAt,
    this.readyAt,
    this.collectedAt,
    this.remindedAt,
  });

  final String id;
  final String type; // 'preorder' | 'counter'
  final String? userId; // null = anonymous counter sale
  final String? customerName;
  final List<OrderItem> items;
  final int totalSen;
  final String status; // 'pending' | 'ready' | 'collected' | 'cancelled'
  final bool noPlasticBag;
  final String? pickupCode;
  final int pointsEarned;

  /// See PaymentMethod; null = not paid yet, or paid before the app
  /// recorded how (counted as cash).
  final String? paymentMethod;

  /// How the student said at checkout they will pay (a PaymentMethod);
  /// null for counter sales and older orders.
  final String? payWith;

  /// Paid in the app at checkout ([paymentMethod] is then set already):
  /// staff only hand the items over.
  final bool paidInApp;

  /// A cash pre-order paid at the counter before it was packed
  /// ([paymentMethod] is how): staff only hand the items over. Money
  /// taken at the counter is given back by hand if it is cancelled.
  final bool paidAtCounter;

  /// Paid already, in the app or at the counter.
  bool get isPaid => paidInApp || paidAtCounter;

  /// A cash pre-order waiting to be paid at the counter: it is packed only
  /// after that ("To pay").
  bool get needsCounterPayment => isPreorder && isPending && !isPaid;

  /// The payment company's reference, e.g. "pay_test_…".
  final String? paymentRef;

  /// What it was paid with, e.g. "Visa •••• 4242".
  final String? paymentLabel;

  /// Green points spent on it (taken when it is collected; a cancelled
  /// order gives them back by never taking them), and the discount they
  /// give. [totalSen] stays the normal price (what the shop books).
  final int pointsUsed;
  final int pointsDiscountSen;

  /// What was paid in the app (null: nothing yet).
  final int? paidSen;

  /// What the student pays: the total minus the green points discount.
  int get toPaySen => (totalSen - pointsDiscountSen).clamp(0, totalSen);

  /// Paid from the SmartShop wallet (no money taken at the counter).
  bool get paidFromWallet => paymentMethod == PaymentMethod.wallet;
  final String? handledBy;
  final String? cancelReason; // see CancelReason, set by staff only
  final DateTime? createdAt; // null while the server timestamp is pending
  final DateTime? readyAt;
  final DateTime? collectedAt;

  /// When staff last tapped "Remind" on the READY order: the student's
  /// app shows a "come and collect" notification.
  final DateTime? remindedAt;

  bool get isPreorder => type == OrderType.preorder;
  bool get isPending => status == OrderStatus.pending;
  bool get isReady => status == OrderStatus.ready;
  bool get isCollected => status == OrderStatus.collected;
  bool get isCancelled => status == OrderStatus.cancelled;
  bool get wasNotCollected =>
      isCancelled && cancelReason == CancelReason.notCollected;

  /// Paid by DuitNow QR or TNG eWallet (straight into the bank).
  bool get paidByQr =>
      paymentMethod == PaymentMethod.qr ||
      paymentMethod == PaymentMethod.ewallet;

  /// Paid by card (into the bank too). Everything else is in the drawer.
  bool get paidByCard => paymentMethod == PaymentMethod.card;

  /// When the money was taken; for sales and the day's closing.
  DateTime get paidTime => collectedAt ?? sortTime;

  int get itemCount => items.fold(0, (total, i) => total + i.qty);
  int get saveFoodItemCount => saveFoodCountOf(items);

  /// For sorting: a pending server timestamp means "just now".
  DateTime get sortTime => createdAt ?? DateTime.now();

  /// Business rule 7.4: collect on the same day before the koperasi closes.
  /// An order packed after closing time can be collected the next day.
  DateTime? get pickupDeadline {
    final ready = readyAt;
    if (ready == null) return null;
    final closing = DateTime(
      ready.year,
      ready.month,
      ready.day,
      AppRules.closingHour,
    );
    return ready.isBefore(closing)
        ? closing
        : DateTime(
            ready.year,
            ready.month,
            ready.day + 1,
            AppRules.closingHour,
          );
  }

  /// READY but not collected before [pickupDeadline] (S6).
  bool isUncollected({DateTime? now}) {
    final deadline = pickupDeadline;
    return isReady &&
        deadline != null &&
        !(now ?? DateTime.now()).isBefore(deadline);
  }

  factory Order.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    final rawItems = d['items'] as List<dynamic>? ?? const [];
    return Order(
      id: doc.id,
      type: d['type'] as String? ?? OrderType.preorder,
      userId: d['userId'] as String?,
      customerName: d['customerName'] as String?,
      items: [
        for (final i in rawItems)
          if (i is Map) OrderItem.fromMap(Map<String, dynamic>.from(i)),
      ],
      totalSen: readInt(d['totalSen']),
      status: d['status'] as String? ?? OrderStatus.pending,
      noPlasticBag: d['noPlasticBag'] as bool? ?? false,
      pickupCode: d['pickupCode'] as String?,
      pointsEarned: readInt(d['pointsEarned']),
      paymentMethod: d['paymentMethod'] as String?,
      payWith: d['payWith'] as String?,
      paidInApp: d['paidInApp'] as bool? ?? false,
      paidAtCounter: d['paidAtCounter'] as bool? ?? false,
      paymentRef: d['paymentRef'] as String?,
      paymentLabel: d['paymentLabel'] as String?,
      pointsUsed: readInt(d['pointsUsed']),
      pointsDiscountSen: readInt(d['pointsDiscountSen']),
      paidSen: readIntOrNull(d['paidSen']),
      handledBy: d['handledBy'] as String?,
      cancelReason: d['cancelReason'] as String?,
      createdAt: readDate(d['createdAt']),
      readyAt: readDate(d['readyAt']),
      collectedAt: readDate(d['collectedAt']),
      remindedAt: readDate(d['remindedAt']),
    );
  }
}
