import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart' as stripe;
// Stripe's field is built with the new material_ui package, which has its
// own InputDecoration and Theme: it is dressed like the app's fields here.
import 'package:material_ui/material_ui.dart' as mui;

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../models/payment.dart';

/// What has been typed into the secure card field so far: only what the
/// card preview needs, never the number or the CVC.
class EnteredCard {
  const EnteredCard({
    this.brand = CardBrand.other,
    this.last4,
    this.expMonth,
    this.expYear,
    this.complete = false,
  });

  final CardBrand brand;
  final String? last4;
  final int? expMonth;
  final int? expYear;

  /// Number, expiry and CVC are all filled in and look right.
  final bool complete;

  /// "•••• •••• •••• 4242" once the number is in.
  String get number {
    final blank = maskedNumber('', brand);
    final end = last4;
    if (end == null || end.length != 4) return blank;
    return blank.substring(0, blank.length - 4) + end;
  }

  String get expiry => expMonth == null || expYear == null
      ? ''
      : '${expMonth.toString().padLeft(2, '0')}/'
            '${(expYear! % 100).toString().padLeft(2, '0')}';
}

/// Stripe's own card field: the number, expiry and CVC are typed straight
/// into Stripe and never pass through the app.
class SecureCardField extends StatelessWidget {
  const SecureCardField({super.key, required this.onChanged, this.onCvcFocus});

  final ValueChanged<EnteredCard> onChanged;

  /// True while the CVC is being typed (the preview card turns over).
  final ValueChanged<bool>? onCvcFocus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = context.isDark;
    final line = dark ? const Color(0xFF34375A) : const Color(0xFFD5D8E5);
    mui.OutlineInputBorder border(Color color, [double width = 1]) =>
        mui.OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: color, width: width),
        );
    return mui.Theme(
      data: mui.ThemeData(
        brightness: theme.brightness,
        colorSchemeSeed: AppColors.primary,
      ),
      child: stripe.CardField(
        enablePostalCode: false,
        countryCode: 'MY',
        style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 16),
        cursorColor: AppColors.primaryBright,
        decoration: mui.InputDecoration(
          labelText: context.tr('Card number, expiry and CVC'),
          labelStyle: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          prefixIcon: Icon(
            Icons.credit_card_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          filled: true,
          fillColor: dark ? const Color(0xFF1F2240) : Colors.white,
          border: border(line),
          enabledBorder: border(line),
          focusedBorder: border(AppColors.primaryBright, 2),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
        onCardChanged: (d) => onChanged(
          EnteredCard(
            brand: cardBrandNamed(d?.brand),
            last4: d?.last4,
            expMonth: d?.expiryMonth,
            expYear: d?.expiryYear,
            complete: d?.complete ?? false,
          ),
        ),
        onFocus: (field) => onCvcFocus?.call(field == stripe.CardFieldName.cvc),
      ),
    );
  }
}
