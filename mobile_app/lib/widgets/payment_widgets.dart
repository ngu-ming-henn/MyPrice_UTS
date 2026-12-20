import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../core/utils/format.dart';
import '../models/payment.dart';
import '../l10n/strings.dart';

/// What a way to pay looks like: its card colours, icon and how it works.
class PayStyle {
  const PayStyle({
    required this.icon,
    required this.colors,
    required this.short,
    required this.line,
    required this.steps,
  });

  final IconData icon;
  final List<Color> colors;

  /// Under the swatch, e.g. "TNG / QR".
  final String short;

  /// One line on the card's front.
  final String line;

  /// "How to pay" on the card's back.
  final List<String> steps;
}

PayStyle payStyleOf(String method) => switch (method) {
  PaymentMethod.wallet => const PayStyle(
    icon: Icons.wallet_rounded,
    colors: [Color(0xFF1A1A6E), Color(0xFF3949AB), Color(0xFFC9A227)],
    short: 'Wallet',
    line: 'Pay from your SmartShop wallet in one tap.',
    steps: [
      'Top up your wallet by card or TNG eWallet',
      'Pay from the balance in one tap',
      'Paid: just show your pickup QR and collect',
    ],
  ),
  PaymentMethod.card => const PayStyle(
    icon: Icons.credit_card_rounded,
    colors: [Color(0xFF6A4CF0), Color(0xFFE85C9C), Color(0xFFFFA45B)],
    short: 'Card',
    line: 'Pay now with a saved card. Your bank may ask for a code.',
    steps: [
      'Pick a saved card, or add one',
      'Pay; your bank may text you a code to type in',
      'Paid: just show your pickup QR and collect',
    ],
  ),
  PaymentMethod.ewallet => const PayStyle(
    icon: Icons.account_balance_wallet_rounded,
    colors: [Color(0xFF00337F), Color(0xFF1565D8), Color(0xFF3FA2F6)],
    short: 'TNG eWallet',
    line: 'Pay now: approve the payment in TNG eWallet with your PIN.',
    steps: [
      'Tap Pay: TNG eWallet asks you to approve',
      'Check the amount and enter your PIN',
      'Paid: just show your pickup QR and collect',
    ],
  ),
  PaymentMethod.qr => const PayStyle(
    icon: Icons.qr_code_2_rounded,
    colors: [Color(0xFF8E0E3F), Color(0xFFD81B60), Color(0xFFFF6F91)],
    short: 'DuitNow QR',
    line:
        'Pay now: scan the DuitNow QR with any bank or e-wallet app '
        '(Boost, GrabPay, MAE…).',
    steps: [
      'Tap Pay: a DuitNow QR with the amount appears',
      'Scan it with your bank or e-wallet app and approve',
      'Paid: just show your pickup QR and collect',
    ],
  ),
  _ => const PayStyle(
    icon: Icons.payments_rounded,
    colors: [Color(0xFF075E45), Color(0xFF14946A), Color(0xFF4CC38A)],
    short: 'Cash',
    line: 'Pay in cash at the counter first. We pack it after you pay.',
    steps: [
      'Show your pickup QR at the counter and pay the total in cash',
      'Staff pack your order; we tell you when it is ready',
      'Show your pickup QR again to collect',
    ],
  ),
};

/// The card designs a student can pick for a saved card (like a bank
/// app's card designs): name and gradient.
const cardDesigns = <(String, List<Color>)>[
  ('Aurora', [Color(0xFF5B3FD9), Color(0xFF8E6BFF), Color(0xFFB79CFF)]),
  ('Midnight', [Color(0xFF14141F), Color(0xFF2A2A3D), Color(0xFF464663)]),
  ('Sunset', [Color(0xFFFF5F6D), Color(0xFFFF8E53), Color(0xFFFFC371)]),
  ('Ocean', [Color(0xFF0B4F9C), Color(0xFF1E88E5), Color(0xFF4FC3F7)]),
  ('Forest', [Color(0xFF0B5D3B), Color(0xFF138A5A), Color(0xFF3CB97F)]),
  ('Prism', [Color(0xFF6A4CF0), Color(0xFFE85C9C), Color(0xFFFFA45B)]),
];

/// A wallet card for one way to pay: the gradient front, or the back with
/// the steps. Grows taller when the text is large.
class PayCard extends StatelessWidget {
  const PayCard({
    super.key,
    required this.method,
    this.back = false,
    this.totalSen,
    this.balanceSen,
  });

  final String method;
  final bool back;
  final int? totalSen;

  /// The wallet's balance (on the wallet's card).
  final int? balanceSen;

  @override
  Widget build(BuildContext context) {
    final style = payStyleOf(method);
    final theme = Theme.of(context);
    const white = Colors.white;
    return LayoutBuilder(
      builder: (context, box) => Container(
        constraints: BoxConstraints(minHeight: box.maxWidth / 1.62),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: back
                ? [style.colors.last, style.colors.first]
                : style.colors,
          ),
          boxShadow: [
            BoxShadow(
              color: style.colors[1].withValues(alpha: 0.38),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              // Soft light circles, like a printed card.
              Positioned(
                right: -40,
                top: -50,
                child: _Glow(size: box.maxWidth * 0.62),
              ),
              Positioned(
                left: -30,
                bottom: -70,
                child: _Glow(size: box.maxWidth * 0.5),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: back
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('How to pay'),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          for (var i = 0; i < style.steps.length; i++)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 11,
                                    backgroundColor: white.withValues(
                                      alpha: 0.92,
                                    ),
                                    child: Text(
                                      '${i + 1}',
                                      style: TextStyle(
                                        color: style.colors.first,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      context.tr(style.steps[i]),
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(color: white),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(style.icon, color: white, size: 26),
                              ),
                              const Spacer(),
                              if (method == PaymentMethod.card) ...[
                                const _Chip(),
                                const SizedBox(width: 8),
                                const Icon(Icons.contactless, color: white),
                              ] else
                                Text(
                                  'SmartShop Pay',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: white.withValues(alpha: 0.85),
                                    letterSpacing: 1.2,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Text(
                            context.tr(PaymentMethod.choiceLabel(method)),
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            method == PaymentMethod.wallet && balanceSen != null
                                ? context.tr('Balance: {amount}', {
                                    'amount': formatRM(balanceSen!),
                                  })
                                : context.tr(style.line),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: white.withValues(alpha: 0.88),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr(
                                    method == PaymentMethod.cash
                                        ? 'PAY AT UTS KOPERASI'
                                        : 'PAY NOW · TEST MODE',
                                  ),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: white.withValues(alpha: 0.75),
                                    letterSpacing: 1.6,
                                  ),
                                ),
                              ),
                              if (totalSen != null)
                                Text(
                                  formatRM(totalSen!),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0),
        ],
      ),
    ),
  );
}

/// The gold chip of a bank card.
class _Chip extends StatelessWidget {
  const _Chip();

  @override
  Widget build(BuildContext context) => Container(
    width: 34,
    height: 26,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(6),
      gradient: const LinearGradient(
        colors: [Color(0xFFF7E08A), Color(0xFFD4AF37), Color(0xFFF1D77A)],
      ),
    ),
    child: CustomPaint(painter: _ChipLines()),
  );
}

class _ChipLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF9C7A1E).withValues(alpha: 0.6)
      ..strokeWidth = 1;
    canvas
      ..drawLine(
        Offset(size.width / 3, 0),
        Offset(size.width / 3, size.height),
        p,
      )
      ..drawLine(
        Offset(size.width * 2 / 3, 0),
        Offset(size.width * 2 / 3, size.height),
        p,
      )
      ..drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        p,
      );
  }

  @override
  bool shouldRepaint(_ChipLines oldDelegate) => false;
}

/// Turns the card over (3D, around the upright axis) whenever [child]'s
/// key changes.
class FlipSwitcher extends StatelessWidget {
  const FlipSwitcher({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 620),
      layoutBuilder: (current, previous) =>
          Stack(alignment: Alignment.center, children: [...previous, ?current]),
      transitionBuilder: (card, animation) {
        final coming = card.key == child.key;
        return AnimatedBuilder(
          animation: animation,
          child: card,
          builder: (context, card) {
            // 0 -> 1 over the whole flip: the old card turns to its edge in
            // the first half, the new one turns in from the edge after.
            final p = coming ? animation.value : 1 - animation.value;
            final half = coming ? (p - 0.5) * 2 : p * 2;
            if (half < 0 || half > 1) {
              return Opacity(opacity: 0, child: card);
            }
            final angle = coming
                ? -(1 - Curves.easeOutCubic.transform(half)) * math.pi / 2
                : Curves.easeInCubic.transform(half) * math.pi / 2;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(angle),
              child: card,
            );
          },
        );
      },
      child: child,
    );
  }
}

/// A saved (or being typed) bank card, like a real one: chip, number,
/// name, expiry and brand, in the chosen design. [back] shows the CVV
/// strip (while the CVV is typed).
class SavedCardView extends StatelessWidget {
  const SavedCardView({
    super.key,
    required this.brand,
    required this.number,
    required this.holder,
    required this.expiry,
    this.design = 0,
    this.back = false,
    this.cvc = '',
  });

  /// From a saved card.
  factory SavedCardView.of(SavedCard card, {Key? key}) => SavedCardView(
    key: key,
    brand: card.brand,
    number: '•••• •••• •••• ${card.last4}',
    holder: card.holder,
    expiry: card.expiry,
    design: card.design,
  );

  final CardBrand brand;

  /// As shown: "4242 4242 42•• ••••" or "•••• •••• •••• 4242".
  final String number;
  final String holder;
  final String expiry;
  final int design;
  final bool back;
  final String cvc;

  @override
  Widget build(BuildContext context) {
    final colors = cardDesigns[design % cardDesigns.length].$2;
    final theme = Theme.of(context);
    const white = Colors.white;
    final mono = theme.textTheme.titleMedium?.copyWith(
      color: white,
      fontWeight: FontWeight.w600,
      letterSpacing: 2,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Semantics(
      label: back
          ? context.tr('Back of the card')
          : '${brandName(brand)} ${number.replaceAll('•', '')}',
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1.62,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: back ? colors.reversed.toList() : colors,
            ),
            boxShadow: [
              BoxShadow(
                color: colors[1].withValues(alpha: 0.4),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LayoutBuilder(
              builder: (context, box) => Stack(
                children: [
                  Positioned(
                    right: -40,
                    top: -60,
                    child: _Glow(size: box.maxWidth * 0.7),
                  ),
                  if (back) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      top: box.maxHeight * 0.16,
                      height: box.maxHeight * 0.2,
                      child: const ColoredBox(color: Color(0xE6101018)),
                    ),
                    Positioned(
                      left: 20,
                      right: 20,
                      top: box.maxHeight * 0.48,
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 34,
                              color: white.withValues(alpha: 0.85),
                            ),
                          ),
                          Container(
                            width: 64,
                            height: 34,
                            alignment: Alignment.center,
                            color: white,
                            child: Text(
                              cvc.isEmpty ? 'CVV' : cvc,
                              style: const TextStyle(
                                color: Color(0xFF222222),
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const _Chip(),
                              const SizedBox(width: 8),
                              const Icon(Icons.contactless, color: white),
                              const Spacer(),
                              Text(
                                'SmartShop',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: white.withValues(alpha: 0.85),
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(number, style: mono),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  holder.isEmpty
                                      ? context.tr('YOUR NAME')
                                      : holder.toUpperCase(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: white,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    expiry.isEmpty ? 'MM/YY' : expiry,
                                    style: theme.textTheme.labelLarge?.copyWith(
                                      color: white,
                                    ),
                                  ),
                                  Text(
                                    brandName(brand).toUpperCase(),
                                    style: const TextStyle(
                                      color: white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "+ Add a card": a dashed card-shaped tile.
class AddCardTile extends StatelessWidget {
  const AddCardTile({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: context.tr('Add a card'),
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1.62,
        child: Material(
          color: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: theme.colorScheme.primary.withValues(alpha: 0.5),
              width: 1.5,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      Icons.add_card_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.tr('Add a card'),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    context.tr('Saved safely: only the last 4 digits are kept'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "How will you pay?": a swatch for each way to pay, and above them the
/// chosen way: the student's saved cards to swipe through (and "Add a
/// card"), or a card for the wallet, TNG eWallet or DuitNow QR (tap it to
/// see how to pay).
class PaymentChoice extends StatefulWidget {
  const PaymentChoice({
    super.key,
    required this.value,
    required this.onChanged,
    this.totalSen,
    this.cards = const [],
    this.cardToken,
    this.onCard,
    this.onAddCard,
    this.testMode = true,
    this.walletSen,
  });

  /// The wallet's balance, shown on its card.
  final int? walletSen;

  final String value;
  final ValueChanged<String> onChanged;
  final int? totalSen;
  final List<SavedCard> cards;
  final String? cardToken;
  final ValueChanged<String?>? onCard;
  final VoidCallback? onAddCard;
  final bool testMode;

  @override
  State<PaymentChoice> createState() => _PaymentChoiceState();
}

class _PaymentChoiceState extends State<PaymentChoice> {
  bool _back = false;
  final _pages = PageController(viewportFraction: 0.88);

  @override
  void didUpdateWidget(PaymentChoice old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _back = false;
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Widget _cards(BuildContext context) {
    final cards = widget.cards;
    if (cards.isEmpty) {
      return AddCardTile(onTap: () => widget.onAddCard?.call());
    }
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: box.maxWidth * 0.88 / 1.62 + 24,
        child: PageView.builder(
          controller: _pages,
          itemCount: cards.length + 1,
          onPageChanged: (i) =>
              widget.onCard?.call(i < cards.length ? cards[i].token : null),
          itemBuilder: (context, i) => Padding(
            padding: const EdgeInsets.fromLTRB(6, 4, 6, 20),
            child: AnimatedScale(
              scale: i < cards.length && cards[i].token == widget.cardToken
                  ? 1
                  : 0.94,
              duration: const Duration(milliseconds: 250),
              child: i < cards.length
                  ? SavedCardView.of(cards[i])
                  : AddCardTile(onTap: () => widget.onAddCard?.call()),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: widget.value == PaymentMethod.card
              ? KeyedSubtree(
                  key: const ValueKey('cards'),
                  child: _cards(context),
                )
              : Semantics(
                  key: ValueKey(widget.value),
                  button: true,
                  label: context.tr(PaymentMethod.choiceLabel(widget.value)),
                  hint: context.tr(
                    _back
                        ? 'Tap to turn the card back'
                        : 'Tap to see how to pay',
                  ),
                  excludeSemantics: !_back,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() => _back = !_back);
                    },
                    child: FlipSwitcher(
                      child: PayCard(
                        key: ValueKey('${widget.value}-$_back'),
                        method: widget.value,
                        back: _back,
                        totalSen: widget.totalSen,
                        balanceSen: widget.walletSen,
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 14),
        // All swatches as tall as the tallest (a two-line name).
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final method in studentPaymentChoices) ...[
                if (method != studentPaymentChoices.first)
                  const SizedBox(width: 8),
                Expanded(
                  child: _Swatch(
                    method: method,
                    selected: method == widget.value,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onChanged(method);
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          widget.value == PaymentMethod.cash
              ? context.tr(
                  'Pay at the counter first: staff pack your order after you '
                  'pay.',
                )
              : widget.value == PaymentMethod.wallet
              ? context.tr(
                  'Paid from your wallet balance now. A cancelled order goes '
                  'back to your wallet.',
                )
              : widget.testMode
              ? context.tr(
                  'Test mode: no real money moves. Cards are kept only as a '
                  'token and the last 4 digits, never the full number or CVV.',
                )
              : context.tr(
                  'Cards are kept only as a token and the last 4 digits, '
                  'never the full number or CVV.',
                ),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.method,
    required this.selected,
    required this.onTap,
  });

  final String method;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = payStyleOf(method);
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: context.tr(PaymentMethod.choiceLabel(method)),
      excludeSemantics: true,
      child: AnimatedScale(
        scale: selected ? 1.04 : 1,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutBack,
        child: Material(
          color: selected
              ? style.colors[1].withValues(alpha: 0.12)
              : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? style.colors[1] : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
              child: Column(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: style.colors),
                    ),
                    child: Icon(style.icon, color: Colors.white, size: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(style.short),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
