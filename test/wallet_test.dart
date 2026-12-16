import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/utils/errors.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/money.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/payment.dart';
import 'package:smartshop/models/wallet.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/wallet_service.dart';

/// The SmartShop wallet (top up, pay, refunds) and green points spent as a
/// discount, and how the owner's money adds up.
void main() {
  late FakeFirebaseFirestore db;
  late OrderService orders;
  late WalletService wallet;

  const ali = AppUser(
    uid: 'stu1',
    name: 'Ali',
    email: 'ali@student.uts.edu.my',
    studentId: 'BCS1',
    role: UserRoles.student,
    greenPoints: 300,
  );
  const items = [
    OrderItem(
      productId: 'a',
      name: 'Nasi Lemak',
      unitPriceSen: 350,
      qty: 2,
      isSaveFood: false,
    ),
    OrderItem(
      productId: 'b',
      name: 'Milo Ais (cup)',
      unitPriceSen: 300,
      qty: 1,
      isSaveFood: false,
    ),
  ]; // RM 10.00

  Future<AppUser> me() async =>
      AppUser.fromDoc(await db.collection('users').doc('stu1').get());
  Future<Order> order(String id) async =>
      Order.fromDoc(await db.collection('orders').doc(id).get());

  /// The shop's products at prices [a] and [b] (sen), plenty in stock.
  Future<void> shelf(int a, int b) async {
    await db.collection('products').doc('a').set({
      'name': 'Nasi Lemak',
      'priceSen': a,
      'stock': 50,
    });
    await db.collection('products').doc('b').set({
      'name': 'Milo Ais (cup)',
      'priceSen': b,
      'stock': 50,
    });
  }

  setUp(() async {
    db = FakeFirebaseFirestore();
    orders = OrderService(db: db);
    wallet = WalletService(db: db);
    await db.collection('users').doc('stu1').set({
      'name': 'Ali',
      'role': UserRoles.student,
      'greenPoints': 300,
    });
  });

  final receipt = PaymentReceipt(
    method: PaymentMethod.ewallet,
    reference: 'pay_test_1',
    label: 'TNG eWallet',
    paidAt: DateTime(2026, 12, 14, 10),
  );

  test('top up, pay from the wallet, refund on cancel', () async {
    await wallet.topUp('stu1', 2000, receipt);
    expect((await me()).walletSen, 2000);
    expect((await me()).walletMoves.single.kind, WalletMoveKind.topUp);

    final placed = await orders.placePreorder(
      user: ali,
      items: items,
      noPlasticBag: true,
      fromWallet: true,
    );
    expect((await me()).walletSen, 1000);
    final paid = await order(placed.orderId);
    expect(paid.paidInApp, isTrue);
    expect(paid.paidFromWallet, isTrue);
    expect(paid.paidSen, 1000);

    // Not enough left for another one.
    await expectLater(
      orders.placePreorder(
        user: ali,
        items: [...items, ...items],
        noPlasticBag: true,
        fromWallet: true,
      ),
      throwsA(isA<AppException>()),
    );

    await orders.cancelPending(placed.orderId);
    expect((await me()).walletSen, 2000);
    expect((await me()).walletMoves.map((m) => m.kind), [
      WalletMoveKind.refund,
      WalletMoveKind.pay,
      WalletMoveKind.topUp,
    ]);
  });

  test('a top-up is RM 1 to RM 500', () async {
    await expectLater(
      wallet.topUp('stu1', 50, receipt),
      throwsA(isA<AppException>()),
    );
    await expectLater(
      wallet.topUp('stu1', 50001, receipt),
      throwsA(isA<AppException>()),
    );
  });

  test('a pre-order paid in the app needs its receipt', () async {
    await expectLater(
      orders.placePreorder(
        user: ali,
        items: items,
        noPlasticBag: true,
        payWith: PaymentMethod.card,
      ),
      throwsA(isA<AppException>()),
    );
    expect((await db.collection('orders').get()).docs, isEmpty);
  });

  test('a cash pre-order is paid at the counter before it is packed', () async {
    await shelf(350, 300); // the prices it was ordered at
    final placed = await orders.placePreorder(
      user: ali,
      items: items, // RM 10.00
      noPlasticBag: true,
    );
    var o = await order(placed.orderId);
    expect(o.needsCounterPayment, isTrue);
    expect(o.payWith, PaymentMethod.cash);
    // Not packed before it is paid.
    await expectLater(
      orders.acceptAndPack(o.id, staffId: 'staff-1'),
      throwsA(isA<AppException>()),
    );

    final changed = await orders.markPaidAtCounter(
      o.id,
      staffId: 'staff-1',
      paymentMethod: PaymentMethod.cash,
      expectedToPaySen: 1000,
    );
    expect(changed, isNull);
    o = await order(o.id);
    expect(o.paidAtCounter, isTrue);
    expect(o.isPaid, isTrue);
    expect(o.needsCounterPayment, isFalse);
    expect(o.paymentMethod, PaymentMethod.cash);
    expect(o.paidSen, 1000);
    // Paid at the counter: the student cannot cancel it in the app.
    await expectLater(orders.cancelPending(o.id), throwsA(isA<AppException>()));

    await orders.acceptAndPack(o.id, staffId: 'staff-1');
    o = await order(o.id);
    expect(o.isReady, isTrue);
    expect(o.totalSen, 1000);
  });

  test('remind: the READY order gets the time staff tapped it', () async {
    final ref = await db.collection('orders').add({
      'type': OrderType.preorder,
      'userId': 'stu1',
      'items': [for (final i in items) i.toMap()],
      'totalSen': 1000,
      'status': OrderStatus.ready,
      'paidInApp': true,
      'paymentMethod': PaymentMethod.wallet,
    });
    expect((await order(ref.id)).remindedAt, isNull);
    await orders.remind(ref.id);
    expect((await order(ref.id)).remindedAt, isNotNull);
  });

  test('green points: a discount now, taken when collected', () async {
    final placed = await orders.placePreorder(
      user: ali,
      items: items,
      noPlasticBag: true,
      paid: receipt,
      pointsUsed: 200,
    );
    final o = await order(placed.orderId);
    expect(o.totalSen, 1000); // the shop books the normal price
    expect(o.pointsDiscountSen, 200);
    expect(o.toPaySen, 800);
    expect((await me()).greenPoints, 300); // not taken yet

    await db.collection('orders').doc(o.id).update({
      'status': OrderStatus.ready,
    });
    await orders.markCollected(
      o.id,
      staffId: 'staff-1',
      paymentMethod: receipt.method,
    );
    // 300 - 200 spent + 5 for no plastic bag.
    expect((await me()).greenPoints, 105);
  });

  test('points on an order: whole hundreds, never more than it costs', () {
    expect(usablePoints(250, 950), 200);
    expect(usablePoints(1000, 350), 300);
    expect(usablePoints(50, 950), 0);
    expect(pointsDiscountSen(200), 200);
  });

  test("the owner's money: normal prices, points and wallet apart", () {
    Order sold(String id, String method, {int points = 0}) => Order(
      id: id,
      type: OrderType.preorder,
      userId: 'stu1',
      customerName: 'Ali',
      items: items,
      totalSen: 1000,
      status: OrderStatus.collected,
      noPlasticBag: true,
      pickupCode: 'ABC234',
      pointsEarned: 5,
      paymentMethod: method,
      pointsUsed: points,
      pointsDiscountSen: points,
    );
    final t = SalesTotals.of([
      sold('1', PaymentMethod.cash, points: 200), // RM 8 cash, RM 2 points
      sold('2', PaymentMethod.wallet), // RM 10 from a wallet
      sold('3', PaymentMethod.qr, points: 100), // RM 9 QR, RM 1 points
    ], const {});
    expect(t.salesSen, 3000);
    expect(t.pointsSen, 300);
    expect(t.walletSen, 1000);
    expect(t.qrSen, 900);
    expect(t.cashSen, 800); // what is in the drawer
  });

  test('paying at the counter at lower prices: points never take off more '
      '(and staff are told the new amount first)', () async {
    final placed = await orders.placePreorder(
      user: ali,
      items: items, // RM 10.00
      noPlasticBag: false,
      pointsUsed: 300,
    );
    await shelf(100, 50); // now RM 2.50
    // Staff were shown RM 7.00: nothing is paid, the new prices are saved.
    final changed = await orders.markPaidAtCounter(
      placed.orderId,
      staffId: 'staff-1',
      paymentMethod: PaymentMethod.cash,
      expectedToPaySen: 700,
    );
    expect(changed, 50);
    var o = await order(placed.orderId);
    expect(o.isPaid, isFalse);
    expect(o.totalSen, 250);
    expect(o.pointsUsed, 200);
    expect(o.pointsDiscountSen, 200);
    expect(o.toPaySen, 50);
    // They take RM 0.50 and tap again.
    expect(
      await orders.markPaidAtCounter(
        o.id,
        staffId: 'staff-1',
        paymentMethod: PaymentMethod.cash,
        expectedToPaySen: o.toPaySen,
      ),
      isNull,
    );
    o = await order(o.id);
    expect(o.paidAtCounter, isTrue);
    expect(o.paidSen, 50);
  });

  test('an order paid in the app keeps the price it was paid at', () async {
    await wallet.topUp('stu1', 2000, receipt);
    final placed = await orders.placePreorder(
      user: ali,
      items: items, // RM 10.00
      noPlasticBag: false,
      fromWallet: true,
    );
    await shelf(500, 500); // now RM 15.00
    await orders.acceptAndPack(placed.orderId, staffId: 'staff-1');
    final o = await order(placed.orderId);
    expect(o.totalSen, 1000);
    expect(o.toPaySen, o.paidSen);
  });

  test(
    'wallet payments are up to RM 500 (a refund can always go back)',
    () async {
      await wallet.topUp('stu1', 50000, receipt);
      await wallet.topUp('stu1', 50000, receipt);
      await expectLater(
        orders.placePreorder(
          user: ali,
          items: const [
            OrderItem(
              productId: 'c',
              name: 'Calculator',
              unitPriceSen: 60000,
              qty: 1,
              isSaveFood: false,
            ),
          ],
          noPlasticBag: false,
          fromWallet: true,
        ),
        throwsA(isA<AppException>()),
      );
      expect((await me()).walletSen, 100000);
    },
  );

  test('profit counts the points discount; points never above the order', () {
    Order sold(String id, {int points = 0, int total = 1000}) => Order(
      id: id,
      type: OrderType.preorder,
      userId: 'stu1',
      customerName: 'Ali',
      items: items,
      totalSen: total,
      status: OrderStatus.collected,
      noPlasticBag: false,
      pickupCode: 'ABC234',
      pointsEarned: 0,
      paymentMethod: PaymentMethod.cash,
      pointsUsed: points,
      pointsDiscountSen: points,
    );
    // Nasi Lemak costs RM 2.50 (2 sold for RM 7.00); the Milo has no cost.
    const costs = {'a': 250};
    expect(SalesTotals.of([sold('1')], costs).profitSen, 200);
    // RM 2.00 off the whole order: RM 1.40 of it on the Nasi Lemak.
    expect(SalesTotals.of([sold('1', points: 200)], costs).profitSen, 60);

    final over = SalesTotals.of([sold('2', points: 600, total: 400)], costs);
    expect(over.pointsSen, 400);
    expect(over.cashSen, 0);
  });
}
