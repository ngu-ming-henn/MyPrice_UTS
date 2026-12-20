import 'package:flutter/foundation.dart';

import '../models/app_user.dart';
import '../models/payment.dart';
import '../models/wallet.dart';
import '../services/card_store.dart';
import '../services/payment_gateway.dart';
import '../services/wallet_service.dart';

/// Paying in the app: the student's saved cards (kept on this phone) and
/// the payment company (Stripe's test mode, or the app's own). Views pay
/// and save cards through this, never through the services.
class WalletViewModel extends ChangeNotifier {
  WalletViewModel(
    this._store,
    this._gateway, {
    required String Function() uid,
    Listenable? account,
    AppUser? Function()? user,
    WalletService? walletService,
  }) : _uid = uid,
       _account = account,
       _user = user,
       _walletService = walletService {
    _store.addListener(notifyListeners);
    // Another account: other saved cards.
    _account?.addListener(notifyListeners);
  }

  final CardStore _store;
  final PaymentGateway _gateway;
  final String Function() _uid;
  final Listenable? _account;
  final AppUser? Function()? _user;
  final WalletService? _walletService;

  /// The SmartShop wallet's balance and history (newest first).
  int get balanceSen => _user?.call()?.walletSen ?? 0;
  List<WalletMove> get moves => _user?.call()?.walletMoves ?? const [];

  /// Green points (100 = RM 1.00 off at checkout).
  int get greenPoints => _user?.call()?.greenPoints ?? 0;

  /// Adds a top-up paid in the app ([receipt]) to the wallet.
  Future<void> topUp(int amountSen, PaymentReceipt receipt) =>
      _walletService!.topUp(_uid(), amountSen, receipt);

  /// No real money moves: show "Test mode".
  bool get testMode => _gateway.testMode;

  /// Cards are typed into Stripe's own secure field ([addEnteredCard]),
  /// not the app's form ([addCard]).
  bool get secureCardField => _gateway.secureCardField;

  /// This student's saved cards that can pay here, newest first.
  List<SavedCard> get cards =>
      _store.cardsFor(_uid()).where(_gateway.owns).toList();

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

  /// Saves the card typed into Stripe's secure card field.
  Future<SavedCard> addEnteredCard({
    required String holder,
    int design = 0,
  }) async {
    final card = await _gateway.saveEnteredCard(holder: holder, design: design);
    await _store.add(_uid(), card);
    return card;
  }

  /// Gone from the phone at once; the payment company is told after.
  Future<void> removeCard(String token) async {
    final card = cards.where((c) => c.token == token).firstOrNull;
    await _store.remove(_uid(), token);
    if (card == null) return;
    try {
      await _gateway.forgetCard(card);
    } catch (e) {
      // Offline: the card is still off this phone, it cannot pay from here.
      debugPrint('Could not remove the card at the payment company: $e');
    }
  }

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
