import 'dart:convert';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/utils/errors.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/payment.dart';
import 'package:smartshop/services/card_store.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/payment_gateway.dart';
import 'package:smartshop/services/stripe_gateway.dart';
import 'package:smartshop/viewmodels/common/order_view_model.dart';
import 'package:smartshop/viewmodels/staff/orders_queue_view_model.dart';
import 'package:smartshop/viewmodels/wallet_view_model.dart';
import 'package:smartshop/widgets/secure_card_field.dart';

/// Stands in for Stripe's SDK on the phone.
class FakeStripeSdk implements StripeSdk {
  final calls = <String>[];
  Object? failPayment;

  @override
  Future<StripeCard> cardFromField({required String holder}) async {
    calls.add('card $holder');
    return const StripeCard(
      id: 'pm_123',
      brand: 'Visa',
      last4: '4242',
      expMonth: 12,
      expYear: 2031,
    );
  }

  @override
  Future<void> confirmSetup(String clientSecret, String cardId) async =>
      calls.add('setup $clientSecret $cardId');

  @override
  Future<void> confirmPayment(String clientSecret, String cardId) async {
    calls.add('pay $clientSecret $cardId');
    if (failPayment != null) throw failPayment!;
  }
}

/// Stands in for the payment server: records each call, answers from
/// [answers] (path -> status and body).
class FakeServer {
  final requests = <(String, Map<String, dynamic>, String?)>[];
  final answers = <String, (int, Object)>{
    'setup': (200, {'clientSecret': 'seti_1_secret'}),
    'pay': (200, {'id': 'pi_1', 'clientSecret': 'pi_1_secret'}),
    'detach': (200, {'ok': true}),
    'refund': (200, {'refunded': true, 'id': 're_1'}),
  };

  late final client = MockClient((req) async {
    final path = req.url.pathSegments.last;
    requests.add((
      path,
      jsonDecode(req.body) as Map<String, dynamic>,
      req.headers['Authorization'],
    ));
    final (status, body) = answers[path]!;
    return http.Response(
      body is String ? body : jsonEncode(body),
      status,
      headers: {'content-type': 'application/json'},
    );
  });

  List<String> get paths => [for (final r in requests) r.$1];
}

/// Records refunds (the test mode's gateway otherwise).
class RecordingGateway extends SandboxGateway {
  RecordingGateway() : super(delay: Duration.zero);
  final refunds = <(String, String)>[];

  @override
  Future<void> refund({
    required String orderId,
    required String reference,
  }) async => refunds.add((orderId, reference));
}

void main() {
  late FakeStripeSdk sdk;
  late FakeServer server;
  late StripeGateway gateway;
  String? token = 'firebase-token';

  setUp(() {
    sdk = FakeStripeSdk();
    server = FakeServer();
    token = 'firebase-token';
    gateway = StripeGateway(
      server: PaymentServer(
        'https://pay.example/',
        idToken: () async => token,
        client: server.client,
      ),
      sdk: sdk,
      others: SandboxGateway(delay: Duration.zero),
    );
  });

  const card = SavedCard(
    token: 'pm_123',
    brand: CardBrand.visa,
    last4: '4242',
    holder: 'ALI',
    expMonth: 12,
    expYear: 2099,
  );

  group('Stripe cards', () {
    test('saving: Stripe reads its own field; the server gets no card '
        'number', () async {
      final saved = await gateway.saveEnteredCard(holder: ' ALI ', design: 3);
      expect(sdk.calls, ['card ALI', 'setup seti_1_secret pm_123']);
      expect(server.paths, ['setup']);
      expect(server.requests.single.$2, isEmpty);
      expect(server.requests.single.$3, 'Bearer firebase-token');
      expect(saved.token, 'pm_123');
      expect(saved.label, 'Visa •••• 4242');
      expect(saved.expiry, '12/31');
      expect(saved.design, 3);
      expect(gateway.owns(saved), isTrue);
    });

    test('paying: the server starts it, Stripe confirms it', () async {
      final charge = await gateway.chargeCard(card, 950);
      expect(server.requests.single.$2, {
        'paymentMethod': 'pm_123',
        'amountSen': 950,
      });
      expect(sdk.calls, ['pay pi_1_secret pm_123']);
      expect(charge.needsCode, isFalse);
      expect(charge.receipt!.reference, 'pi_1');
      expect(charge.receipt!.method, PaymentMethod.card);
      expect(charge.receipt!.label, 'Visa •••• 4242');
    });

    test('under RM 2.00 is not sent to Stripe', () async {
      await expectLater(
        gateway.chargeCard(card, minCardSen - 1),
        throwsA(isA<AppException>()),
      );
      expect(server.requests, isEmpty);
    });

    test('problems become messages for the student', () async {
      server.answers['pay'] = (402, {'error': 'Your card was declined.'});
      await expectLater(
        gateway.chargeCard(card, 950),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            'Your card was declined.',
          ),
        ),
      );
      server.answers['pay'] = (500, 'Internal error');
      await expectLater(
        gateway.chargeCard(card, 950),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            'The payment server said no (HTTP 500).',
          ),
        ),
      );
      // Declined by the bank on Stripe's side.
      server.answers['pay'] = (200, {'id': 'pi_2', 'clientSecret': 's'});
      sdk.failPayment = const AppException('Your card was declined.');
      await expectLater(
        gateway.chargeCard(card, 950),
        throwsA(isA<AppException>()),
      );
      // Signed out.
      token = null;
      server.requests.clear();
      await expectLater(
        gateway.saveEnteredCard(holder: 'ALI'),
        throwsA(isA<AppException>()),
      );
      expect(server.requests, isEmpty);
    });

    test('no connection', () async {
      final offline = StripeGateway(
        server: PaymentServer(
          'https://pay.example',
          idToken: () async => 't',
          client: MockClient((_) => throw http.ClientException('offline')),
        ),
        sdk: sdk,
      );
      await expectLater(
        offline.chargeCard(card, 950),
        throwsA(
          isA<AppException>().having(
            (e) => e.message,
            'message',
            contains('No connection'),
          ),
        ),
      );
    });

    test(
      'removing a card tells Stripe; refunds only for Stripe payments',
      () async {
        await gateway.forgetCard(card);
        expect(server.requests.single.$1, 'detach');
        expect(server.requests.single.$2, {'paymentMethod': 'pm_123'});

        server.requests.clear();
        await gateway.refund(orderId: 'o1', reference: 'pay_test_abc');
        expect(server.requests, isEmpty);
        await gateway.refund(orderId: 'o1', reference: 'pi_1');
        expect(server.requests.single.$1, 'refund');
        expect(server.requests.single.$2, {'orderId': 'o1'});
      },
    );

    test('TNG eWallet and DuitNow stay in the app test mode', () async {
      expect(
        (await gateway.payWithEwallet(950, TestCards.pin)).method,
        PaymentMethod.ewallet,
      );
      expect(gateway.duitNowQr(950), startsWith('DUITNOW-TEST|'));
      expect(server.requests, isEmpty);
    });

    test('the wallet shows only cards that can pay in this mode', () async {
      SharedPreferences.setMockInitialValues({});
      final store = CardStore(await SharedPreferences.getInstance());
      await store.add(
        'stu1',
        const SavedCard(
          token: 'tok_test_old',
          brand: CardBrand.visa,
          last4: '1111',
          holder: 'ALI',
          expMonth: 1,
          expYear: 2099,
        ),
      );
      await store.add('stu1', card);
      final stripeWallet = WalletViewModel(store, gateway, uid: () => 'stu1');
      final testWallet = WalletViewModel(
        store,
        SandboxGateway(delay: Duration.zero),
        uid: () => 'stu1',
      );
      expect(stripeWallet.secureCardField, isTrue);
      expect(stripeWallet.cards.map((c) => c.last4), ['4242']);
      expect(testWallet.cards.map((c) => c.last4), ['1111']);

      await stripeWallet.removeCard('pm_123');
      expect(server.paths, ['detach']);
      expect(store.cardsFor('stu1').map((c) => c.last4), ['1111']);
    });
  });

  group('the card preview from Stripe\'s field', () {
    test('only the last 4 digits and the expiry', () {
      expect(const EnteredCard().number, '•••• •••• •••• ••••');
      expect(
        const EnteredCard(brand: CardBrand.visa, last4: '4242').number,
        '•••• •••• •••• 4242',
      );
      expect(
        const EnteredCard(brand: CardBrand.amex, last4: '0005').number,
        '•••• •••••• •0005',
      );
      expect(const EnteredCard(expMonth: 3, expYear: 2031).expiry, '03/31');
      expect(cardBrandNamed('MasterCard'), CardBrand.mastercard);
      expect(cardBrandNamed('AmericanExpress'), CardBrand.amex);
      expect(cardBrandNamed('Unknown'), CardBrand.other);
    });
  });

  group('cancelled orders paid in the app get their money back', () {
    late FakeFirebaseFirestore db;
    late OrderService orders;
    late RecordingGateway payments;

    const milo = OrderItem(
      productId: 'a',
      name: 'Milo Ais (cup)',
      unitPriceSen: 300,
      qty: 1,
      isSaveFood: false,
    );

    Future<String> place({required PaymentReceipt paid}) async {
      final placed = await orders.placePreorder(
        user: const AppUser(
          uid: 'stu1',
          name: 'Ali',
          email: 'ali@student.uts.edu.my',
          studentId: 'BCS1',
          role: UserRoles.student,
          greenPoints: 0,
        ),
        items: const [milo],
        noPlasticBag: true,
        paid: paid,
      );
      return placed.orderId;
    }

    /// A pay-at-the-counter order from before pre-orders had to be paid in
    /// the app.
    Future<String> placeUnpaid() async {
      final ref = await db.collection('orders').add({
        'type': OrderType.preorder,
        'userId': 'stu1',
        'customerName': 'Ali',
        'items': [milo.toMap()],
        'totalSen': 300,
        'status': OrderStatus.pending,
        'noPlasticBag': true,
        'payWith': PaymentMethod.cash,
        'pickupCode': 'ABC234',
        'pointsEarned': 5,
        'createdAt': DateTime.now(),
      });
      return ref.id;
    }

    final receipt = PaymentReceipt(
      method: PaymentMethod.card,
      reference: 'pi_42',
      label: 'Visa •••• 4242',
      paidAt: DateTime(2026, 12, 1),
    );

    setUp(() {
      db = FakeFirebaseFirestore();
      orders = OrderService(db: db);
      payments = RecordingGateway();
    });

    test('the student cancels', () async {
      final paidId = await place(paid: receipt);
      final cashId = await placeUnpaid();
      for (final id in [paidId, cashId]) {
        final vm = OrderViewModel(orders, id, payments: payments);
        await pumpEventQueue();
        await vm.cancel();
        expect(vm.error, isNull);
        vm.dispose();
      }
      expect(payments.refunds, [(paidId, 'pi_42')]);
    });

    test('staff cancel one', () async {
      final id = await place(paid: receipt);
      final vm = OrdersQueueViewModel(orders, 'staff-1', payments: payments);
      await pumpEventQueue();
      await vm.cancel(vm.pending.single);
      expect(payments.refunds, [(id, 'pi_42')]);
      final order = Order.fromDoc(await db.collection('orders').doc(id).get());
      expect(order.status, OrderStatus.cancelled);
      vm.dispose();
    });
  });
}
