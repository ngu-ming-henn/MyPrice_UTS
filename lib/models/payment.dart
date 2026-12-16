import '../core/constants.dart';

// Paying in the app: saved cards and what a finished payment gives back.
// Like a real payment company, the app never keeps a full card number or
// the CVV: once the card is saved it only has a token, the brand, the last
// 4 digits, the name and the expiry date.

/// Card networks the app recognises from the number.
enum CardBrand { visa, mastercard, amex, other }

String digitsOnly(String s) => s.replaceAll(RegExp(r'\D'), '');

CardBrand brandOf(String number) {
  final d = digitsOnly(number);
  if (d.startsWith('4')) return CardBrand.visa;
  if (d.length >= 2) {
    final two = int.parse(d.substring(0, 2));
    if (two == 34 || two == 37) return CardBrand.amex;
    if (two >= 51 && two <= 55) return CardBrand.mastercard;
  }
  if (d.length >= 4) {
    final four = int.parse(d.substring(0, 4));
    if (four >= 2221 && four <= 2720) return CardBrand.mastercard;
  }
  return CardBrand.other;
}

/// The brand as the payment company names it ("Visa", "MasterCard",
/// "AmericanExpress", "amex"…).
CardBrand cardBrandNamed(String? name) {
  final n = (name ?? '').toLowerCase();
  if (n.contains('visa')) return CardBrand.visa;
  if (n.contains('master')) return CardBrand.mastercard;
  if (n.contains('amex') || n.contains('american')) return CardBrand.amex;
  return CardBrand.other;
}

String brandName(CardBrand brand) => switch (brand) {
  CardBrand.visa => 'Visa',
  CardBrand.mastercard => 'Mastercard',
  CardBrand.amex => 'Amex',
  CardBrand.other => 'Card',
};

/// Card numbers end with a check digit (the Luhn check): a typo in one
/// digit, or two digits swapped, is caught before anything is sent.
bool luhnValid(String number) {
  final d = digitsOnly(number);
  if (d.length < 12 || d.length > 19) return false;
  var sum = 0;
  for (var i = 0; i < d.length; i++) {
    var n = int.parse(d[d.length - 1 - i]);
    if (i.isOdd) {
      n *= 2;
      if (n > 9) n -= 9;
    }
    sum += n;
  }
  return sum % 10 == 0;
}

/// Digits a card number of [brand] has (Amex 15, others 16).
int cardLength(CardBrand brand) => brand == CardBrand.amex ? 15 : 16;

/// The card number shown while typing: "4242 4242 42•• ••••".
String maskedNumber(String typed, CardBrand brand) {
  final d = digitsOnly(typed);
  final length = cardLength(brand);
  final chars = [for (var i = 0; i < length; i++) i < d.length ? d[i] : '•'];
  final groups = brand == CardBrand.amex ? [4, 6, 5] : [4, 4, 4, 4];
  final out = <String>[];
  var at = 0;
  for (final g in groups) {
    out.add(chars.sublist(at, at + g).join());
    at += g;
  }
  return out.join(' ');
}

/// A card saved on this phone.
class SavedCard {
  const SavedCard({
    required this.token,
    required this.brand,
    required this.last4,
    required this.holder,
    required this.expMonth,
    required this.expYear,
    this.design = 0,
  });

  /// What the payment company gave back for the card ("tok_test_…").
  final String token;
  final CardBrand brand;
  final String last4;
  final String holder;
  final int expMonth;
  final int expYear;

  /// Which card design the student picked.
  final int design;

  String get label => '${brandName(brand)} •••• $last4';
  String get expiry =>
      '${expMonth.toString().padLeft(2, '0')}/${(expYear % 100).toString().padLeft(2, '0')}';

  bool isExpired(DateTime now) =>
      DateTime(expYear, expMonth + 1).isBefore(DateTime(now.year, now.month));

  Map<String, Object> toJson() => {
    'token': token,
    'brand': brand.name,
    'last4': last4,
    'holder': holder,
    'expMonth': expMonth,
    'expYear': expYear,
    'design': design,
  };

  factory SavedCard.fromJson(Map<String, dynamic> j) => SavedCard(
    token: j['token'] as String,
    brand: CardBrand.values.firstWhere(
      (b) => b.name == j['brand'],
      orElse: () => CardBrand.other,
    ),
    last4: j['last4'] as String,
    holder: j['holder'] as String? ?? '',
    expMonth: j['expMonth'] as int,
    expYear: j['expYear'] as int,
    design: j['design'] as int? ?? 0,
  );
}

/// A finished payment: saved on the order.
class PaymentReceipt {
  const PaymentReceipt({
    required this.method,
    required this.reference,
    required this.label,
    required this.paidAt,
  });

  /// A PaymentMethod: card, ewallet or qr.
  final String method;

  /// The payment company's reference ("pay_test_…").
  final String reference;

  /// What it was paid with: "Visa •••• 4242", "TNG eWallet", "DuitNow QR".
  final String label;
  final DateTime paidAt;
}

/// The test cards of the test mode (the same idea as the payment
/// companies' sandboxes): one is paid at once, one is declined, one asks
/// for the bank's code first.
class TestCards {
  TestCards._();
  static const paid = '4242424242424242';
  static const declined = '4000000000000002';
  static const needsCode = '4000002760003184';

  /// The code the test bank "sends", and the test e-wallet PIN.
  static const code = '123456';
  static const pin = '123456';

  /// Stripe's test cards, typed into Stripe's card field (any future
  /// expiry, any CVC): paid; asks the bank (3-D Secure) every time; saves
  /// but is declined when paying.
  static const stripe = [
    ('4242 4242 4242 4242', 'Paid'),
    ('4000 0027 6000 3184', 'Asks the bank to check'),
    ('4000 0000 0000 0341', 'Declined when paying'),
  ];
}

/// Stripe's smallest charge in ringgit: RM 2.00.
const minCardSen = 200;

/// The ways a student pays for a pre-order. It is always paid before staff
/// pack it: in the app, or for cash at the counter first ("To pay").
const studentPaymentChoices = [
  PaymentMethod.wallet,
  PaymentMethod.card,
  PaymentMethod.ewallet,
  PaymentMethod.cash,
];

/// A card payment that has started: done, or waiting for the bank's code
/// (3-D Secure: the bank texts the student a code to type in).
class CardCharge {
  const CardCharge({required this.card, required this.amountSen, this.receipt});
  final SavedCard card;
  final int amountSen;

  /// Null while the bank's code is still needed.
  final PaymentReceipt? receipt;

  bool get needsCode => receipt == null;
}
