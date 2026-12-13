import 'package:flutter/foundation.dart';

import '../models/payment.dart';
import '../services/card_store.dart';
import '../services/payment_gateway.dart';

/// Paying in the app: the student's saved cards (kept on this phone) and
/// the payment company (test mode for now). Views pay and save cards
/// through this, never through the services.
class WalletViewModel extends ChangeNotifier {
  WalletViewModel(
    this._store,
    this._gateway, {
    required String Function() uid,
    Listenable? account,
  }) : _uid = uid,
       _account = account {
    _store.addListener(notifyListeners);
    // Another account: other saved cards.
    _account?.addListener(notifyListeners);
  }

  final CardStore _store;
  final PaymentGateway _gateway;
  final String Function() _uid;
  final Listenable? _account;

  /// No real money moves: show "Test mode".
  bool get testMode => _gateway.testMode;

  /// This student's saved cards, newest first.
  List<SavedCard> get cards => _store.cardsFor(_uid());

  /// Sends the card to the payment company and keeps what it gives back
  /// (a token and the last 4 digits).
  Future<SavedCard> addCard({
    required String number,
    required String holder,
    required int expMonth,
    required int expYear,
    required String cvc,
    int design = 0,
  }) async {
    final card = await _gateway.saveCard(
      number: number,
      holder: holder,
      expMonth: expMonth,
      expYear: expYear,
      cvc: cvc,
      design: design,
    );
    await _store.add(_uid(), card);
    return card;
  }

  Future<void> removeCard(String token) => _store.remove(_uid(), token);

  Future<CardCharge> chargeCard(SavedCard card, int amountSen) =>
      _gateway.chargeCard(card, amountSen);

  Future<PaymentReceipt> confirmCode(CardCharge charge, String code) =>
      _gateway.confirmCode(charge, code);

  Future<PaymentReceipt> payWithEwallet(int amountSen, String pin) =>
      _gateway.payWithEwallet(amountSen, pin);

  String duitNowQr(int amountSen) => _gateway.duitNowQr(amountSen);

  Future<PaymentReceipt> qrPaid(int amountSen) => _gateway.qrPaid(amountSen);

  @override
  void dispose() {
    _store.removeListener(notifyListeners);
    _account?.removeListener(notifyListeners);
    super.dispose();
  }
}
