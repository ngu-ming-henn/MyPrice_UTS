import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils/errors.dart';
import '../../l10n/strings.dart';
import '../../models/payment.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/wallet_view_model.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_widgets.dart';
import '../../widgets/secure_card_field.dart';

/// Add a card: the card fills in as it is typed, turns over for the CVV,
/// and wears the design picked under it. Saving sends the card to the
/// payment company, which gives back a token; the phone keeps only the
/// token, brand, last 4 digits, name and expiry. Returns the saved card.
///
/// With Stripe on, the number, expiry and CVC are typed into Stripe's own
/// secure field instead of the app's, and never pass through the app.
class AddCardScreen extends StatefulWidget {
  const AddCardScreen({super.key});

  @override
  State<AddCardScreen> createState() => _AddCardScreenState();
}

class _AddCardScreenState extends State<AddCardScreen> {
  final _number = TextEditingController();
  final _name = TextEditingController();
  final _expiry = TextEditingController();
  final _cvc = TextEditingController();
  final _cvcFocus = FocusNode();
  int _design = 0;
  bool _busy = false;
  String? _problem;

  /// Stripe's card field: what it says has been typed, and whether the
  /// CVC is being typed.
  EnteredCard _entered = const EnteredCard();
  bool _enteringCvc = false;

  @override
  void initState() {
    super.initState();
    for (final c in [_number, _name, _expiry, _cvc]) {
      c.addListener(() => setState(() {}));
    }
    _cvcFocus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_number, _name, _expiry, _cvc]) {
      c.dispose();
    }
    _cvcFocus.dispose();
    super.dispose();
  }

  void _fillTest(String number) {
    final now = DateTime.now();
    _number.text = _CardNumberFormatter.format(number);
    _name.text = context.read<AuthViewModel>().user?.name ?? 'UTS STUDENT';
    _expiry.text = '12/${((now.year + 3) % 100).toString().padLeft(2, '0')}';
    _cvc.text = '123';
  }

  void _copyTest(String number) {
    Clipboard.setData(ClipboardData(text: digitsOnly(number)));
    showSnack(context, context.tr('Copied. Paste it into the card number.'));
  }

  Future<void> _save() async {
    final wallet = context.read<WalletViewModel>();
    if (wallet.secureCardField) return _saveEntered(wallet);
    final expiry = digitsOnly(_expiry.text);
    if (expiry.length != 4) {
      setState(() => _problem = context.tr('Enter the expiry date as MM/YY.'));
      return;
    }
    if (_name.text.trim().isEmpty) {
      setState(() => _problem = context.tr('Enter the name on the card.'));
      return;
    }
    await _saving(
      () => wallet.addCard(
        number: _number.text,
        holder: _name.text,
        expMonth: int.parse(expiry.substring(0, 2)),
        expYear: 2000 + int.parse(expiry.substring(2)),
        cvc: _cvc.text,
        design: _design,
      ),
    );
  }

  /// Stripe's card field: Stripe checks the card with the bank (its own
  /// page, if the card asks for it) and saves it.
  Future<void> _saveEntered(WalletViewModel wallet) async {
    if (_name.text.trim().isEmpty) {
      setState(() => _problem = context.tr('Enter the name on the card.'));
      return;
    }
    if (!_entered.complete) {
      setState(
        () => _problem = context.tr('Fill in the card number, expiry and CVC.'),
      );
      return;
    }
    await _saving(
      () => wallet.addEnteredCard(holder: _name.text, design: _design),
    );
  }

  Future<void> _saving(Future<SavedCard> Function() save) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final card = await save();
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      context.pop(card);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _problem = friendlyError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secure = context.read<WalletViewModel>().secureCardField;
    final brand = secure ? _entered.brand : brandOf(_number.text);
    final back = secure ? _enteringCvc : _cvcFocus.hasFocus;
    final nameField = TextField(
      controller: _name,
      textCapitalization: TextCapitalization.characters,
      autofillHints: const [AutofillHints.creditCardName],
      textInputAction: TextInputAction.next,
      decoration: InputDecoration(
        labelText: context.tr('Name on card'),
        prefixIcon: const Icon(Icons.person_outline),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Add a card'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          // The card as it will look; it turns over for the CVV.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: FlipSwitcher(
              child: SavedCardView(
                key: ValueKey(back),
                brand: brand,
                number: secure
                    ? _entered.number
                    : maskedNumber(_number.text, brand),
                holder: _name.text,
                expiry: secure ? _entered.expiry : _expiry.text,
                design: _design,
                back: back,
                // Stripe's field never tells the app the CVC.
                cvc: secure ? '' : _cvc.text,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(
                context.tr('Card design'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(cardDesigns[_design].$1, style: theme.textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < cardDesigns.length; i++)
                Semantics(
                  button: true,
                  selected: i == _design,
                  label: context.tr('Card design {name}', {
                    'name': cardDesigns[i].$1,
                  }),
                  excludeSemantics: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _design = i),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: cardDesigns[i].$2,
                          ),
                          border: Border.all(
                            color: i == _design
                                ? theme.colorScheme.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          if (secure) ...[
            nameField,
            const SizedBox(height: 12),
            SecureCardField(
              onChanged: (card) => setState(() => _entered = card),
              onCvcFocus: (cvc) => setState(() => _enteringCvc = cvc),
            ),
          ] else ...[
            TextField(
              controller: _number,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.creditCardNumber],
              inputFormatters: [_CardNumberFormatter()],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.tr('Card number'),
                prefixIcon: const Icon(Icons.credit_card_rounded),
                suffixText: _number.text.isEmpty ? null : brandName(brand),
              ),
            ),
            const SizedBox(height: 12),
            nameField,
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _expiry,
                    keyboardType: TextInputType.number,
                    autofillHints: const [
                      AutofillHints.creditCardExpirationDate,
                    ],
                    inputFormatters: [_ExpiryFormatter()],
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: context.tr('Expiry'),
                      hintText: 'MM/YY',
                      prefixIcon: const Icon(Icons.event_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _cvc,
                    focusNode: _cvcFocus,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    autofillHints: const [AutofillHints.creditCardSecurityCode],
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(4),
                    ],
                    onSubmitted: (_) => _save(),
                    decoration: InputDecoration(
                      labelText: 'CVV',
                      prefixIcon: const Icon(Icons.lock_outline),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          // Test mode: the payment company's test cards.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🧪 ${secure ? context.tr('Stripe test mode: use a test card') : context.tr('Test mode: use a test card')}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                if (secure) ...[
                  // Stripe's field cannot be filled in by the app: copy and
                  // paste.
                  for (final (number, label) in TestCards.stripe)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        number,
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(context.tr(label)),
                      trailing: IconButton(
                        tooltip: context.tr('Copy'),
                        icon: const Icon(Icons.copy_rounded),
                        onPressed: () => _copyTest(number),
                      ),
                    ),
                  Text(
                    context.tr('Any future expiry date and any 3-digit CVC.'),
                    style: theme.textTheme.bodySmall,
                  ),
                ] else
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (number, label) in [
                        (TestCards.paid, 'Paid'),
                        (TestCards.needsCode, 'Asks for a code'),
                        (TestCards.declined, 'Declined'),
                      ])
                        ActionChip(
                          label: Text(
                            '•••• ${number.substring(12)} · ${context.tr(label)}',
                          ),
                          onPressed: () => _fillTest(number),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _problem!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          GradientButton(
            label: context.tr('Save card'),
            icon: Icons.lock_rounded,
            busy: _busy,
            onPressed: _save,
          ),
          const SizedBox(height: 10),
          Text(
            secure
                ? context.tr(
                    'Secured by Stripe: the card number goes straight to '
                    'Stripe and never passes through this app. This phone '
                    'keeps only a token and the last 4 digits.',
                  )
                : context.tr(
                    'Only a token and the last 4 digits are kept on this '
                    'phone. The full card number and CVV are never saved.',
                  ),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// "4242424242424242" -> "4242 4242 4242 4242" (Amex 4-6-5).
class _CardNumberFormatter extends TextInputFormatter {
  static String format(String text) {
    final d = digitsOnly(text);
    final brand = brandOf(d);
    final limited = d.substring(0, d.length.clamp(0, cardLength(brand)));
    final groups = brand == CardBrand.amex ? [4, 6, 5] : [4, 4, 4, 4];
    final out = StringBuffer();
    var at = 0;
    for (final g in groups) {
      if (at >= limited.length) break;
      if (out.isNotEmpty) out.write(' ');
      final end = (at + g).clamp(0, limited.length);
      out.write(limited.substring(at, end));
      at = end;
    }
    return out.toString();
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = format(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// "1228" -> "12/28".
class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var d = digitsOnly(newValue.text);
    if (d.length > 4) d = d.substring(0, 4);
    final text = d.length <= 2 ? d : '${d.substring(0, 2)}/${d.substring(2)}';
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
