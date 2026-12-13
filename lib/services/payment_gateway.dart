import 'dart:math';

import '../core/constants.dart';
import '../core/utils/errors.dart';
import '../models/payment.dart';

/// Talks to the payment company. [SandboxGateway] is the test mode used
/// now; a real one (Stripe, Billplz, ToyyibPay…) would do the same steps
/// through a small server that keeps its secret key.
abstract class PaymentGateway {
  /// No real money moves (show "Test mode").
  bool get testMode;

  /// Turns a card into a token. The full number and the CVV go to the
  /// payment company only; the app keeps the token and the last 4 digits.
  Future<SavedCard> saveCard({
    required String number,
    required String holder,
    required int expMonth,
    required int expYear,
    required String cvc,
    int design = 0,
  });

  Future<CardCharge> chargeCard(SavedCard card, int amountSen);

  /// The code the bank sent, for a charge that [CardCharge.needsCode].
  Future<PaymentReceipt> confirmCode(CardCharge charge, String code);

  /// The student approved the payment in their e-wallet with its PIN.
  Future<PaymentReceipt> payWithEwallet(int amountSen, String pin);

  /// The text inside the DuitNow QR for [amountSen].
  String duitNowQr(int amountSen);

  /// The bank app paid the DuitNow QR (test mode: the test button).
  Future<PaymentReceipt> qrPaid(int amountSen);
}

/// Test mode: behaves like a payment company's sandbox, with test cards
/// (see TestCards), a short wait like a real network, and nothing charged.
class SandboxGateway implements PaymentGateway {
  SandboxGateway({Duration? delay, Random? random})
    : _delay = delay ?? const Duration(milliseconds: 900),
      _random = random ?? Random();

  final Duration _delay;
  final Random _random;

  @override
  bool get testMode => true;

  String _id(String prefix) =>
      '${prefix}_test_${List.generate(12, (_) => _random.nextInt(36).toRadixString(36)).join()}';

  Future<void> _wait() => Future<void>.delayed(_delay);

  @override
  Future<SavedCard> saveCard({
    required String number,
    required String holder,
    required int expMonth,
    required int expYear,
    required String cvc,
    int design = 0,
  }) async {
    await _wait();
    final digits = digitsOnly(number);
    final brand = brandOf(digits);
    if (!luhnValid(digits) || digits.length != cardLength(brand)) {
      throw const AppException('This card number is not valid.');
    }
    final now = DateTime.now();
    if (expMonth < 1 ||
        expMonth > 12 ||
        DateTime(
          expYear,
          expMonth + 1,
        ).isBefore(DateTime(now.year, now.month + 1))) {
      throw const AppException('This card has expired.');
    }
    if (digitsOnly(cvc).length != (brand == CardBrand.amex ? 4 : 3)) {
      throw const AppException('Check the CVV on the back of the card.');
    }
    return SavedCard(
      token: _id('tok'),
      brand: brand,
      last4: digits.substring(digits.length - 4),
      holder: holder.trim(),
      expMonth: expMonth,
      expYear: expYear,
      design: design,
    );
  }

  PaymentReceipt _receipt(String method, String label) => PaymentReceipt(
    method: method,
    reference: _id('pay'),
    label: label,
    paidAt: DateTime.now(),
  );

  @override
  Future<CardCharge> chargeCard(SavedCard card, int amountSen) async {
    await _wait();
    if (card.isExpired(DateTime.now())) {
      throw const AppException('This card has expired.');
    }
    // The test cards' last digits decide what the "bank" does.
    if (card.last4 == TestCards.declined.substring(12)) {
      throw const AppException(
        'Your bank declined this card. Try another card.',
      );
    }
    if (card.last4 == TestCards.needsCode.substring(12)) {
      return CardCharge(card: card, amountSen: amountSen);
    }
    return CardCharge(
      card: card,
      amountSen: amountSen,
      receipt: _receipt(PaymentMethod.card, card.label),
    );
  }

  @override
  Future<PaymentReceipt> confirmCode(CardCharge charge, String code) async {
    await _wait();
    if (code != TestCards.code) {
      throw const AppException('Wrong code. Try again.');
    }
    return _receipt(PaymentMethod.card, charge.card.label);
  }

  @override
  Future<PaymentReceipt> payWithEwallet(int amountSen, String pin) async {
    await _wait();
    if (pin != TestCards.pin) throw const AppException('Wrong PIN. Try again.');
    return _receipt(PaymentMethod.ewallet, 'TNG eWallet');
  }

  @override
  String duitNowQr(int amountSen) =>
      'DUITNOW-TEST|UTS KOPERASI SMARTSHOP|${_id('qr')}|$amountSen';

  @override
  Future<PaymentReceipt> qrPaid(int amountSen) async {
    await _wait();
    return _receipt(PaymentMethod.qr, 'DuitNow QR');
  }
}
