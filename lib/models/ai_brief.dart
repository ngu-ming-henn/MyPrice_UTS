import 'package:intl/intl.dart';

import '../core/constants.dart';
import '../core/utils/format.dart';
import 'app_user.dart';
import 'campus_calendar.dart';
import 'product.dart';

/// One message of a chat with the cloud AI.
typedef ChatLine = ({bool fromStudent, String text});

/// The most products the brief lists (the rest are left out).
const briefProductLimit = 300;

/// What the cloud AI (Gemini) is told before the student's question: who
/// it is, how to answer, and the shop's facts right now (opening hours,
/// paying, points, the calendar, the student's points and wallet, every
/// product with its price and stock), so its answers about the shop are
/// true. In English; it replies in the student's language.
String shopBrief({
  required DateTime now,
  required List<Product> products,
  required String languageCode,
  AppUser? user,
}) {
  String day(DateTime d) => DateFormat('EEE d MMM yyyy', 'en_US').format(d);
  String hour(int h) =>
      DateFormat('h:mm a', 'en_US').format(DateTime(2000, 1, 1, h));
  final holiday = holidayOn(now);
  final open =
      holiday == null &&
      AppRules.openWeekdays.contains(now.weekday) &&
      ShopLocation.isOpen(now);
  final coming = comingDates(now, days: 90).take(6);
  final listed = [...products]
    ..sort(
      (a, b) => a.category == b.category
          ? a.name.compareTo(b.name)
          : a.category.compareTo(b.category),
    );

  final b = StringBuffer()
    ..writeln(
      'You are "SmartShop AI", the friendly robot helper in SmartShop, the '
      'app of the UTS Koperasi: the co-op shop of the University of '
      'Technology Sarawak (UTS) in Sibu, Malaysia. Students chat with you '
      'in English, Bahasa Melayu or a mix.',
    )
    ..writeln()
    ..writeln('How to answer:')
    ..writeln(
      '- Reply in the language the student writes in (the app is set to '
      '${languageCode == 'ms' ? 'Bahasa Melayu' : 'English'}).',
    )
    ..writeln(
      '- Plain text only, no Markdown or tables. Keep it short: 1 to 4 '
      'sentences, or a short list with "• ". A friendly emoji is fine.',
    )
    ..writeln(
      '- About the shop (products, prices, stock, hours, paying, points, '
      'wallet, orders) use ONLY the facts below. If something is not in '
      'them, say you are not sure and suggest asking the staff at the '
      'counter. Never make up a product, price or stock.',
    )
    ..writeln(
      '- You cannot place orders, take payments or change anything. Say '
      'where in the app to do it: Search on Home, the cart, Profile > '
      'Wallet, My orders. For meals within a budget the student can ask '
      'you like "lunch under RM8" and the app plans combos.',
    )
    ..writeln(
      '- Other questions (studies, campus life, general knowledge, everyday '
      'talk): answer briefly and helpfully, like a friendly campus helper. '
      'For health, legal or money decisions give general information only '
      'and suggest a professional. Politely decline anything harmful.',
    )
    ..writeln()
    ..writeln(
      'Facts (now: ${day(now)}, ${DateFormat('h:mm a', 'en_US').format(now)}, Malaysia time):',
    )
    ..writeln(
      '- Opening hours: Monday to Friday, ${hour(AppRules.openingHour)} to '
      '${hour(AppRules.closingHour)}, closed on public holidays. Right now: '
      '${open ? 'open' : 'closed'}'
      '${holiday == null ? '' : ' (public holiday: ${holiday.title})'}.',
    )
    ..writeln('- Where: ${ShopLocation.name}, ${ShopLocation.address}.')
    ..writeln(
      '- Paying: a pre-order is paid before staff pack it: in the app when '
      'it is placed (SmartShop wallet, card or TNG eWallet), or in cash at '
      'the counter first (the student shows the pickup QR and pays; then it '
      'is packed). DuitNow QR is not offered for pre-orders. At the counter '
      'a walk-in sale takes cash, card or DuitNow QR.',
    )
    ..writeln(
      '- Pickup: staff pack the pre-order; when it is READY the student '
      'shows its pickup QR at the counter, the same day before closing. A '
      'pending order can be cancelled in My orders.',
    )
    ..writeln(
      '- SmartShop wallet (Profile > Wallet): top up RM 1 to '
      '${formatRM(AppRules.walletTopUpMaxSen)} at a time by card or TNG '
      'eWallet; pay pre-orders up to ${formatRM(AppRules.walletTopUpMaxSen)} '
      'from it; a cancelled order\'s money goes back to it.',
    )
    ..writeln(
      '- Green points: +${AppRules.pointsNoPlasticBag} for an order with no '
      'plastic bag, +${AppRules.pointsPerSaveFoodItem} for each deal item. '
      'At checkout ${AppRules.pointsPerRinggit} points = RM 1.00 off '
      '(taken when the order is collected).',
    );
  if (coming.isNotEmpty) {
    b.writeln('- Campus calendar, coming up:');
    for (final d in coming) {
      final s = d.span;
      final same = s.start == s.end;
      b.writeln(
        '  • ${d.title}: ${day(s.start)}${same ? '' : ' to ${day(s.end)}'}',
      );
    }
  }
  if (user != null) {
    b.writeln(
      '- The student: ${user.name.split(' ').first}, ${user.greenPoints} '
      'green points, wallet ${formatRM(user.walletSen)}.',
    );
  }
  b
    ..writeln()
    ..writeln('Products (name | category | price | stock):');
  for (final p in listed.take(briefProductLimit)) {
    final price = p.isOnSaveFood
        ? '${formatRM(p.effectivePriceSen)} on a deal (normally '
              '${formatRM(p.priceSen)})'
        : formatRM(p.priceSen);
    final stock = p.isOutOfStock
        ? 'out of stock'
        : p.isLowStock
        ? 'only ${p.stock} left'
        : 'in stock';
    b.writeln('- ${p.name} | ${p.category} | $price | $stock');
  }
  return b.toString();
}

/// The AI's reply as plain chat text: Markdown marks (bold, headings,
/// list stars) taken out, lists with "• ".
String plainReply(String text) => text
    .replaceAll(RegExp(r'\*\*|__'), '')
    .replaceAll(RegExp(r'^#{1,6}\s*', multiLine: true), '')
    .replaceAll(RegExp(r'^\s*[*-]\s+', multiLine: true), '• ')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();
