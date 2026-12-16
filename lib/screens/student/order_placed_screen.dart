import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/order.dart';
import '../../viewmodels/common/order_view_model.dart';
import '../../widgets/animated_tick.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/payment_widgets.dart';
import '../../widgets/receipt_view.dart';

/// Right after "Place pre-order": a tick draws itself, "Thank you", and
/// what happens next (pick up, how to pay). "Track my order" opens the
/// pickup QR ([OrderViewModel]).
class OrderPlacedScreen extends StatelessWidget {
  const OrderPlacedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<OrderViewModel>();
    final order = vm.order;
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: vm.error != null
            ? ErrorView(error: vm.error!)
            : vm.loading || order == null
            ? const LoadingView()
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
                children: [
                  const Center(child: AnimatedTick(size: 104)),
                  const SizedBox(height: 22),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 350),
                    child: Column(
                      children: [
                        Text(
                          context.tr('Thank you for your order!'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr('Order {no}', {'no': receiptNo(order.id)}),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          order.needsCounterPayment
                              ? context.tr(
                                  'Pay at the counter first. We pack it after '
                                  'you pay and tell you when it is ready.',
                                )
                              : context.tr(
                                  'We will tell you when it is packed and ready.',
                                ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 550),
                    child: _Summary(order: order),
                  ),
                ],
              ),
      ),
      bottomNavigationBar: order == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                // Less side padding so both labels fit on one line on a
                // phone; with a big font they wrap, centred.
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => context.go('/home'),
                        child: Text(
                          context.tr('Continue shopping'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () =>
                            context.pushReplacement('/order/${order.id}'),
                        child: Text(
                          context.tr('Track my order'),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final pay = order.payWith ?? PaymentMethod.cash;
    final style = payStyleOf(pay);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OrderItemsList(order: order),
            const Divider(height: 24),
            _InfoRow(
              icon: Icons.storefront_rounded,
              color: context.brand,
              label: context.tr('Pick up'),
              value: context.tr('UTS Koperasi counter'),
            ),
            _InfoRow(
              icon: order.isPaid ? Icons.check_circle_rounded : style.icon,
              color: order.isPaid ? context.eco : style.colors[1],
              label: context.tr('Payment'),
              value: order.paidInApp
                  ? context.tr('Paid with {method}', {
                      'method': order.paymentLabel ?? '',
                    })
                  : order.paidAtCounter
                  ? context.tr('Paid with {method}', {
                      'method': context.tr(
                        PaymentMethod.label(order.paymentMethod),
                      ),
                    })
                  : '${context.tr(PaymentMethod.choiceLabel(pay))} · '
                        '${context.tr('pay at the counter first')}',
            ),
            if (order.pointsEarned > 0)
              _InfoRow(
                icon: Icons.eco,
                color: context.eco,
                label: context.tr('Green points'),
                value: context.tr('+{points} when collected', {
                  'points': order.pointsEarned,
                }),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(value, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
