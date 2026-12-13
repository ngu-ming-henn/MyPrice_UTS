import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../viewmodels/cart_view_model.dart';
import 'cart_fly.dart';
import 'motion.dart';

/// Cart icon with the number of items, for app bars. Items added with
/// [flyToCart] fly into it, and it bounces when they land.
class CartButton extends StatefulWidget {
  const CartButton({super.key});

  @override
  State<CartButton> createState() => _CartButtonState();
}

class _CartButtonState extends State<CartButton>
    with SingleTickerProviderStateMixin
    implements CartTarget {
  final _icon = GlobalKey();
  late final AnimationController _bump = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    CartTargets.add(this);
  }

  @override
  void dispose() {
    CartTargets.remove(this);
    _bump.dispose();
    super.dispose();
  }

  @override
  Offset? get center {
    // Only the cart icon of the page in front counts.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return null;
    final box = _icon.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  @override
  void bump() {
    if (mounted) _bump.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartViewModel, int>((c) => c.itemCount);
    return IconButton(
      key: _icon,
      tooltip: context.tr('Cart'),
      onPressed: () => context.push('/cart'),
      icon: AnimatedBuilder(
        animation: _bump,
        builder: (context, child) => Transform.scale(
          // A quick swell and settle.
          scale:
              1 +
              0.35 *
                  Curves.easeOut.transform(
                    (1 - (2 * _bump.value - 1).abs()).clamp(0, 1),
                  ),
          child: child,
        ),
        child: Badge(
          isLabelVisible: count > 0,
          backgroundColor: AppColors.accent,
          textColor: AppColors.textOnAccent,
          // Bounces whenever the number changes.
          label: AnimatedSwitcher(
            duration: const Duration(milliseconds: 450),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: CurvedAnimation(
                parent: animation,
                curve: Curves.elasticOut,
              ),
              child: child,
            ),
            child: Text('$count', key: ValueKey(count)),
          ),
          child: const Icon(Icons.shopping_cart_outlined),
        ),
      ),
    );
  }
}

/// "🌱 120" chip in the student app bar: opens the wallet (points live
/// there with the balance).
class GreenPointsChip extends StatelessWidget {
  const GreenPointsChip({super.key, required this.points});
  final int points;

  @override
  Widget build(BuildContext context) {
    // The pill is small; the whole bar height around it can be tapped (at
    // least 48 px, Android's accessibility minimum).
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => context.push('/wallet'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: context.eco.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.eco, size: 18, color: context.eco),
                const SizedBox(width: 4),
                Semantics(
                  label: context.tr('{points} green points', {
                    'points': points,
                  }),
                  excludeSemantics: true,
                  child: CountUp(
                    value: points,
                    style: TextStyle(
                      color: context.eco,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
