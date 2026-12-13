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
    expect(
      (await me()).walletMoves.map((m) => m.kind),
      [WalletMoveKind.refund, WalletMoveKind.pay, WalletMoveKind.topUp],
    );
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

  test('green points: a discount now, taken when collected', () async {
    final placed = await orders.placePreorder(
      user: ali,
      items: items,
      noPlasticBag: true,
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
      paymentMethod: PaymentMethod.cash,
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
}
