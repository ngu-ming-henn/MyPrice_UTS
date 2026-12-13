import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/utils/errors.dart';
import '../core/utils/firestore_helpers.dart';
import '../models/payment.dart';
import '../models/wallet.dart';

/// The SmartShop wallet's top-ups. Paying orders from it and the refunds
/// of cancelled ones happen together with the order (OrderService).
class WalletService {
  WalletService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  /// Adds [amountSen], paid in the app ([receipt]), to [uid]'s wallet.
  /// Test mode: the payment is the test mode's (or Stripe's test cards);
  /// a live shop would let its payment server credit the wallet.
  Future<void> topUp(String uid, int amountSen, PaymentReceipt receipt) async {
    if (amountSen < 100 || amountSen > AppRules.walletTopUpMaxSen) {
      throw const AppException('Top up between RM 1.00 and RM 500.00.');
    }
    final ref = _db.collection('users').doc(uid);
    return _db.runTransaction((tx) async {
      final user = (await tx.get(ref)).data() ?? const <String, dynamic>{};
      tx.update(ref, {
        'walletSen': readInt(user['walletSen']) + amountSen,
        'walletMoves': withMove(
          user['walletMoves'],
          WalletMove(
            kind: WalletMoveKind.topUp,
            amountSen: amountSen,
            label: receipt.label,
            at: receipt.paidAt,
            reference: receipt.reference,
          ),
        ),
      });
    });
  }
}
