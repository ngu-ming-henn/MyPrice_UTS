import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../viewmodels/cart_view_model.dart';
import 'motion.dart';

/// Cart icon with the number of items, for app bars.
class CartButton extends StatelessWidget {
  const CartButton({super.key});

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartViewModel, int>((c) => c.itemCount);
    return IconButton(
      tooltip: context.tr('Cart'),
      onPressed: () => context.push('/cart'),
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: AppColors.accent,
        textColor: AppColors.textOnAccent,
        // Bounces whenever the number changes.
        label: AnimatedSwitcher(
          duration: const Duration(milliseconds: 450),
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
            child: child,
          ),
          child: Text('$count', key: ValueKey(count)),
        ),
        child: const Icon(Icons.shopping_cart_outlined),
      ),
    );
  }
}

/// "🌱 120" chip in the student app bar.
class GreenPointsChip extends StatelessWidget {
  const GreenPointsChip({super.key, required this.points});
  final int points;

  @override
  Widget build(BuildContext context) {
    // The pill is small; the whole bar height around it can be tapped (at
    // least 48 px, Android's accessibility minimum).
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: () => context.push('/points'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          widthFactor: 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.eco, size: 18, color: Colors.white),
                const SizedBox(width: 4),
                Semantics(
                  label: context.tr('{points} green points', {
                    'points': points,
                  }),
                  excludeSemantics: true,
                  child: CountUp(
                    value: points,
                    style: const TextStyle(
                      color: Colors.white,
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
