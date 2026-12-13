import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../core/utils/format.dart';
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
  PaymentMethod.qr => const PayStyle(
    icon: Icons.qr_code_2_rounded,
    colors: [Color(0xFF00337F), Color(0xFF1565D8), Color(0xFF3FA2F6)],
    short: 'TNG / QR',
    line:
        "Scan the koperasi's DuitNow QR with TNG eWallet, Boost, GrabPay "
        'or your bank app.',
    steps: [
      'Show your pickup QR at the counter',
      'Scan the DuitNow QR at the counter with TNG eWallet or your bank app',
      'Staff confirm it and your receipt appears in the app',
    ],
  ),
  PaymentMethod.card => const PayStyle(
    icon: Icons.credit_card_rounded,
    colors: [Color(0xFF6A4CF0), Color(0xFFE85C9C), Color(0xFFFFA45B)],
    short: 'Card',
    line: 'Tap or insert your debit or credit card on the counter terminal.',
    steps: [
      'Show your pickup QR at the counter',
      'Tap or insert your debit or credit card',
      'Staff confirm it and your receipt appears in the app',
    ],
  ),
  _ => const PayStyle(
    icon: Icons.payments_rounded,
    colors: [Color(0xFF075E45), Color(0xFF14946A), Color(0xFF4CC38A)],
    short: 'Cash',
    line: 'Pay in cash when you collect. Exact change helps the queue.',
    steps: [
      'Show your pickup QR at the counter',
      'Pay the total in cash',
      'Staff confirm it and your receipt appears in the app',
    ],
  ),
};

/// A wallet card for one way to pay: the gradient front, or the back with
/// the steps. Grows taller when the text is large.
class PayCard extends StatelessWidget {
  const PayCard({
    super.key,
    required this.method,
    this.back = false,
    this.totalSen,
  });

  final String method;
  final bool back;
  final int? totalSen;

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
                            context.tr(style.line),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: white.withValues(alpha: 0.88),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  context.tr('PAY AT UTS KOPERASI'),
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

/// "How will you pay?": the chosen way as a card (tap it to see how to
/// pay) and a swatch for each way under it, like picking a card design.
class PaymentChoice extends StatefulWidget {
  const PaymentChoice({
    super.key,
    required this.value,
    required this.onChanged,
    this.totalSen,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final int? totalSen;

  @override
  State<PaymentChoice> createState() => _PaymentChoiceState();
}

class _PaymentChoiceState extends State<PaymentChoice> {
  bool _back = false;

  @override
  void didUpdateWidget(PaymentChoice old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _back = false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          label: context.tr(PaymentMethod.choiceLabel(widget.value)),
          hint: context.tr(
            _back ? 'Tap to turn the card back' : 'Tap to see how to pay',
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
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            for (final method in PaymentMethod.all) ...[
              if (method != PaymentMethod.all.first) const SizedBox(width: 10),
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
        const SizedBox(height: 8),
        Text(
          context.tr(
            'You pay at the counter when you collect. No card details are '
            'kept in the app.',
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
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: style.colors),
                    ),
                    child: Icon(style.icon, color: Colors.white, size: 19),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(style.short),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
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
