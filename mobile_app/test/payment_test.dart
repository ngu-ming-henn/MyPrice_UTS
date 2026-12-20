import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/core/utils/errors.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/money.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/payment.dart';
import 'package:smartshop/services/card_store.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/payment_gateway.dart';
import 'package:smartshop/viewmodels/wallet_view_model.dart';
import 'package:smartshop/widgets/pay_sheets.dart';

/// Paying in the app (test mode): cards, the test cards' outcomes, what is
/// kept on the phone, and how paid orders count.
void main() {
  final gateway = SandboxGateway(delay: Duration.zero);
  final nextYear = DateTime.now().year + 1;

  Future<SavedCard> save(String number, {String cvc = '123'}) =>
      gateway.saveCard(
        number: number,
        holder: 'Ali',
        expMonth: 12,
        expYear: nextYear,
        cvc: cvc,
      );

  group('cards', () {
    test('brand from the number, and the Luhn check', () {
      expect(brandOf(TestCards.paid), CardBrand.visa);
      expect(brandOf('5555555555554444'), CardBrand.mastercard);
      expect(brandOf('2223003122003222'), CardBrand.mastercard);
      expect(brandOf('378282246310005'), CardBrand.amex);
      for (final n in [
        TestCards.paid,
        TestCards.declined,
        TestCards.needsCode,
      ]) {
        expect(luhnValid(n), isTrue, reason: n);
      }
      // One digit wrong, or two swapped: caught.
      expect(luhnValid('4242424242424241'), isFalse);
      expect(luhnValid('2424424242424242'), isFalse);
    });

    test('the number shows as it is typed', () {
      expect(maskedNumber('424242', CardBrand.visa), '4242 42•• •••• ••••');
      expect(maskedNumber('3782', CardBrand.amex), '3782 •••••• •••••');
    });

    test('saving keeps only a token and the last 4 digits', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final store = CardStore(prefs);
      final card = await save('4242 4242 4242 4242');
      expect(card.last4, '4242');
      expect(card.brand, CardBrand.visa);
      expect(card.token, startsWith('tok_test_'));
      await store.add('stu1', card);

      expect(store.cardsFor('stu1').single.label, 'Visa •••• 4242');
      expect(store.cardsFor('someone-else'), isEmpty);
      final kept = prefs.getString('saved_cards_stu1')!;
      expect(kept, isNot(contains(TestCards.paid)));
      expect(kept, isNot(contains('123'))); // the CVV

      await store.remove('stu1', card.token);
      expect(store.cardsFor('stu1'), isEmpty);
    });

    test('a wrong number, an old card or a short CVV is refused', () async {
      await expectLater(save('4242424242424241'), throwsA(isA<AppException>()));
      await expectLater(
        gateway.saveCard(
          number: TestCards.paid,
          holder: 'Ali',
          expMonth: 1,
          expYear: 2020,
          cvc: '123',
        ),
        throwsA(isA<AppException>()),
      );
      await expectLater(
        save(TestCards.paid, cvc: '12'),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('test mode payments', () {
    test('4242 is paid, 0002 is declined, 3184 asks for the code', () async {
      final paid = await gateway.chargeCard(await save(TestCards.paid), 950);
      expect(paid.needsCode, isFalse);
      expect(paid.receipt!.method, PaymentMethod.card);
      expect(paid.receipt!.label, 'Visa •••• 4242');

      await expectLater(
        gateway.chargeCard(await save(TestCards.declined), 950),
        throwsA(isA<AppException>()),
      );

      final charge = await gateway.chargeCard(
        await save(TestCards.needsCode),
        950,
      );
      expect(charge.needsCode, isTrue);
      await expectLater(
        gateway.confirmCode(charge, '000000'),
        throwsA(isA<AppException>()),
      );
      final receipt = await gateway.confirmCode(charge, TestCards.code);
      expect(receipt.reference, startsWith('pay_test_'));
    });

    test(
      'TNG eWallet needs the PIN; a DuitNow QR is paid by the bank app',
      () async {
        await expectLater(
          gateway.payWithEwallet(950, '111111'),
          throwsA(isA<AppException>()),
        );
        final ewallet = await gateway.payWithEwallet(950, TestCards.pin);
        expect(ewallet.method, PaymentMethod.ewallet);
        expect(gateway.duitNowQr(950), contains('|950'));
        expect((await gateway.qrPaid(950)).method, PaymentMethod.qr);
      },
    );

    testWidgets('card sheet: Pay, the bank code, then Paid', (t) async {
      final card = await t.runAsync(() => save(TestCards.needsCode));
      SharedPreferences.setMockInitialValues({});
      final prefs = await t.runAsync(SharedPreferences.getInstance);
      final wallet = prefs == null
          ? null
          : WalletViewModel(CardStore(prefs), gateway, uid: () => 'stu1');
      PaymentReceipt? result;
      await t.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(useGoogleFonts: false),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async => result = await payWithCard(
                    context,
                    wallet: wallet!,
                    card: card!,
                    amountSen: 950,
                  ),
                  child: const Text('Checkout'),
                ),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Checkout'));
      await t.pumpAndSettle();
      await t.tap(find.text('Pay RM 9.50'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Verify with your bank'), findsOneWidget);
      await t.enterText(find.byType(TextField), TestCards.code);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Paid'), findsOneWidget);
      await t.pump(const Duration(seconds: 2)); // the sheet closes itself
      await t.pumpAndSettle();
      expect(result?.label, 'Visa •••• 3184');
    });
  });

  group('paid orders', () {
    test('a paid pre-order is saved as paid, with its reference', () async {
      final db = FakeFirebaseFirestore();
      final receipt = await gateway.qrPaid(950);
      final placed = await OrderService(db: db).placePreorder(
        user: const AppUser(
          uid: 'stu1',
          name: 'Ali',
          email: 'ali@student.uts.edu.my',
          studentId: 'BCS1',
          role: UserRoles.student,
          greenPoints: 0,
        ),
        items: const [
          OrderItem(
            productId: 'a',
            name: 'Milo Ais (cup)',
            unitPriceSen: 300,
            qty: 1,
            isSaveFood: false,
          ),
        ],
        noPlasticBag: true,
        paid: receipt,
      );
      final order = Order.fromDoc(
        await db.collection('orders').doc(placed.orderId).get(),
      );
      expect(order.paidInApp, isTrue);
      expect(order.paymentMethod, PaymentMethod.qr);
      expect(order.payWith, PaymentMethod.qr);
      expect(order.paymentRef, receipt.reference);
      expect(order.paymentLabel, 'DuitNow QR');
    });

    test('TNG eWallet money goes to the bank, not the drawer', () {
      Order paid(String method) => Order(
        id: method,
        type: OrderType.preorder,
        userId: 'stu1',
        customerName: 'Ali',
        items: const [],
        totalSen: 1000,
        status: OrderStatus.collected,
        noPlasticBag: false,
        pickupCode: 'ABC234',
        pointsEarned: 0,
        paymentMethod: method,
      );
      final t = SalesTotals.of([
        paid(PaymentMethod.ewallet),
        paid(PaymentMethod.card),
        paid(PaymentMethod.cash),
      ], const {});
      expect(t.qrSen, 1000);
      expect(t.cardSen, 1000);
      expect(t.cashSen, 1000);
    });
  });
}
