import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart' as stripe;
import 'package:http/http.dart' as http;

import '../core/constants.dart';
import '../core/utils/errors.dart';
import '../models/payment.dart';
import 'payment_gateway.dart';

/// A card as Stripe gives it back once it is typed in.
class StripeCard {
  const StripeCard({
    required this.id,
    required this.brand,
    required this.last4,
    required this.expMonth,
    required this.expYear,
  });

  /// "pm_…": what the app keeps as the card's token.
  final String id;
  final String brand;
  final String last4;
  final int expMonth;
  final int expYear;
}

/// What Stripe's SDK does on the phone: read its secure card field, and
/// show the bank's check page (3-D Secure) when a card asks for it. An
/// interface so tests can stand in for it.
abstract class StripeSdk {
  /// The card typed into Stripe's card field.
  Future<StripeCard> cardFromField({required String holder});

  /// Saves [cardId] to the student (the bank may check it first).
  Future<void> confirmSetup(String clientSecret, String cardId);

  /// Pays with [cardId] (the bank may check it first).
  Future<void> confirmPayment(String clientSecret, String cardId);
}

/// The real Stripe SDK (Android and iOS).
class FlutterStripeSdk implements StripeSdk {
  const FlutterStripeSdk();

  /// Call once before runApp.
  static Future<void> start(String publishableKey) async {
    stripe.Stripe.publishableKey = publishableKey;
    await stripe.Stripe.instance.applySettings();
  }

  static stripe.PaymentMethodParams _saved(String cardId) =>
      stripe.PaymentMethodParams.cardFromMethodId(
        paymentMethodData: stripe.PaymentMethodDataCardFromMethod(
          paymentMethodId: cardId,
        ),
      );

  @override
  Future<StripeCard> cardFromField({required String holder}) =>
      _guard(() async {
        final pm = await stripe.Stripe.instance.createPaymentMethod(
          params: stripe.PaymentMethodParams.card(
            paymentMethodData: stripe.PaymentMethodData(
              billingDetails: stripe.BillingDetails(name: holder),
            ),
          ),
        );
        return StripeCard(
          id: pm.id,
          brand: pm.card.brand ?? '',
          last4: pm.card.last4 ?? '',
          expMonth: pm.card.expMonth ?? 0,
          expYear: pm.card.expYear ?? 0,
        );
      });

  @override
  Future<void> confirmSetup(String clientSecret, String cardId) =>
      _guard(() async {
        final intent = await stripe.Stripe.instance.confirmSetupIntent(
          paymentIntentClientSecret: clientSecret,
          params: _saved(cardId),
        );
        if (intent.status.toLowerCase() != 'succeeded') {
          throw const AppException(
            'Your bank did not accept this card. Try another card.',
          );
        }
      });

  @override
  Future<void> confirmPayment(String clientSecret, String cardId) => _guard(
    () async {
      final intent = await stripe.Stripe.instance.confirmPayment(
        paymentIntentClientSecret: clientSecret,
        data: _saved(cardId),
      );
      if (intent.status != stripe.PaymentIntentsStatus.Succeeded) {
        throw const AppException('The payment did not go through. Try again.');
      }
    },
  );

  /// Stripe's errors as messages for the student.
  static Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on stripe.StripeException catch (e) {
      if (e.error.code == stripe.FailureCode.Canceled) {
        throw const AppException('Payment cancelled.');
      }
      throw AppException(
        e.error.localizedMessage ??
            e.error.message ??
            'The payment did not go through. Try again.',
      );
    } on stripe.StripeConfigException {
      throw const AppException('Card payments are not set up on this phone.');
    }
  }
}

/// The SmartShop payment server (server/ in this project): it keeps the
/// Stripe secret key. Every call carries the student's sign-in token.
class PaymentServer {
  PaymentServer(
    String url, {
    required Future<String?> Function() idToken,
    http.Client? client,
  }) : _base = Uri.parse(url.endsWith('/') ? url : '$url/'),
       _idToken = idToken,
       _client = client ?? http.Client();

  final Uri _base;
  final Future<String?> Function() _idToken;
  final http.Client _client;

  /// POSTs [body] to [path] ("setup", "pay"…) and returns the answer.
  Future<Map<String, dynamic>> post(
    String path,
    Map<String, Object?> body,
  ) async {
    final token = await _idToken();
    if (token == null) {
      throw const AppException('Sign in again to pay by card.');
    }
    final http.Response res;
    try {
      res = await _client
          .post(
            _base.resolve(path),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw const AppException('The payment server did not answer. Try again.');
    } on http.ClientException {
      throw const AppException(
        'No connection to the payment server. Check your internet.',
      );
    }
    Map<String, dynamic> data;
    try {
      data = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      data = const {};
    }
    if (res.statusCode != 200) {
      debugPrint('Payment server $path: HTTP ${res.statusCode} ${res.body}');
      final error = data['error'];
      throw error is String
          ? AppException(error)
          : AppException('The payment server said no (HTTP {code}).', {
              'code': res.statusCode,
            });
    }
    return data;
  }
}

/// Cards through Stripe's test mode: Stripe's own card field, its real
/// 3-D Secure test page, payments and refunds that show in the Stripe
/// dashboard. TNG eWallet and DuitNow QR stay in the app's own test mode
/// ([others]): each would need its own provider account.
class StripeGateway implements PaymentGateway {
  StripeGateway({
    required PaymentServer server,
    StripeSdk sdk = const FlutterStripeSdk(),
    PaymentGateway? others,
  }) : _server = server,
       _sdk = sdk,
       _others = others ?? SandboxGateway();

  final PaymentServer _server;
  final StripeSdk _sdk;
  final PaymentGateway _others;

  /// The app only takes Stripe TEST keys.
  @override
  bool get testMode => true;

  @override
  bool get secureCardField => true;

  @override
  bool owns(SavedCard card) => card.token.startsWith('pm_');

  @override
  Future<SavedCard> saveCard({
    required String number,
    required String holder,
    required int expMonth,
    required int expYear,
    required String cvc,
    int design = 0,
  }) => throw UnsupportedError('Cards are typed into Stripe\'s card field.');

  @override
  Future<SavedCard> saveEnteredCard({
    required String holder,
    int design = 0,
  }) async {
    final name = holder.trim();
    final card = await _sdk.cardFromField(holder: name);
    final setup = await _server.post('setup', const {});
    await _sdk.confirmSetup(setup['clientSecret'] as String, card.id);
    return SavedCard(
      token: card.id,
      brand: cardBrandNamed(card.brand),
      last4: card.last4,
      holder: name,
      expMonth: card.expMonth,
      expYear: card.expYear,
      design: design,
    );
  }

  @override
  Future<void> forgetCard(SavedCard card) async {
    if (owns(card)) await _server.post('detach', {'paymentMethod': card.token});
  }

  @override
  Future<CardCharge> chargeCard(SavedCard card, int amountSen) async {
    if (card.isExpired(DateTime.now())) {
      throw const AppException('This card has expired.');
    }
    if (amountSen < minCardSen) {
      throw const AppException(
        'Card payments start at RM 2.00. Pick another way to pay.',
      );
    }
    final intent = await _server.post('pay', {
      'paymentMethod': card.token,
      'amountSen': amountSen,
    });
    // Stripe shows the bank's page itself when the card asks for it.
    await _sdk.confirmPayment(intent['clientSecret'] as String, card.token);
    return CardCharge(
      card: card,
      amountSen: amountSen,
      receipt: PaymentReceipt(
        method: PaymentMethod.card,
        reference: intent['id'] as String,
        label: card.label,
        paidAt: DateTime.now(),
      ),
    );
  }

  /// Never needed: Stripe asks the bank itself, on its own page.
  @override
  Future<PaymentReceipt> confirmCode(CardCharge charge, String code) =>
      throw UnsupportedError('Stripe shows the bank\'s check page itself.');

  @override
  Future<PaymentReceipt> payWithEwallet(int amountSen, String pin) =>
      _others.payWithEwallet(amountSen, pin);

  @override
  String duitNowQr(int amountSen) => _others.duitNowQr(amountSen);

  @override
  Future<PaymentReceipt> qrPaid(int amountSen) => _others.qrPaid(amountSen);

  @override
  Future<void> refund({
    required String orderId,
    required String reference,
  }) async {
    // A Stripe payment ("pi_…"): the server checks the order and refunds.
    if (reference.startsWith('pi_')) {
      await _server.post('refund', {'orderId': orderId});
    } else {
      await _others.refund(orderId: orderId, reference: reference);
    }
  }
}
