import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/constants.dart';
import '../core/utils/firestore_helpers.dart';

// The SmartShop wallet: money the student tops up in the app (card, TNG
// eWallet or DuitNow QR) and pays orders with, and green points spent as
// a discount (100 points = RM 1.00). The balance and the last moves are
// kept in the student's own profile (`users/{uid}`: walletSen,
// walletMoves).

/// What happened in the wallet.
class WalletMoveKind {
  WalletMoveKind._();
  static const topUp = 'topup';
  static const pay = 'pay';
  static const refund = 'refund';
}

/// One line of the wallet's history.
class WalletMove {
  const WalletMove({
    required this.kind,
    required this.amountSen,
    required this.label,
    required this.at,
    this.reference,
    this.orderId,
  });

  /// A [WalletMoveKind].
  final String kind;

  /// Positive: money in (top-up, refund). Negative: an order paid.
  final int amountSen;

  /// "Top-up · Visa •••• 4242", "Order K7Q2M9"...
  final String label;
  final DateTime at;

  /// The payment company's reference of a top-up.
  final String? reference;
  final String? orderId;

  Map<String, dynamic> toMap() => {
    'kind': kind,
    'amountSen': amountSen,
    'label': label,
    'at': Timestamp.fromDate(at),
    'reference': ?reference,
    'orderId': ?orderId,
  };

  factory WalletMove.fromMap(Map<String, dynamic> m) => WalletMove(
    kind: m['kind'] as String? ?? WalletMoveKind.topUp,
    amountSen: readInt(m['amountSen']),
    label: m['label'] as String? ?? '',
    at: readDate(m['at']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    reference: m['reference'] as String?,
    orderId: m['orderId'] as String?,
  );
}

/// How many moves the profile keeps (the newest).
const walletHistoryLength = 30;

/// The history with [move] added at the top.
List<Map<String, dynamic>> withMove(Object? history, WalletMove move) => [
  move.toMap(),
  for (final m in (history as List?) ?? const [])
    if (m is Map) Map<String, dynamic>.from(m),
].take(walletHistoryLength).toList();

/// Green points that can go on an order of [totalSen] when [available]:
/// whole hundreds (RM 1.00 each), never more than the order.
int usablePoints(int available, int totalSen) {
  final perRinggit = AppRules.pointsPerRinggit;
  final byPoints = available ~/ perRinggit;
  final byTotal = totalSen ~/ 100;
  return (byPoints < byTotal ? byPoints : byTotal) * perRinggit;
}

/// The discount [points] give: 100 points = RM 1.00.
int pointsDiscountSen(int points) => points ~/ AppRules.pointsPerRinggit * 100;
