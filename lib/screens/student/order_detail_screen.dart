import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/order.dart';
import '../../viewmodels/common/order_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/payment_widgets.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/receipt_view.dart';

/// Pickup QR while the order is pending / ready; digital receipt once
/// collected ([OrderViewModel]).
class OrderDetailScreen extends StatelessWidget {
  const OrderDetailScreen({super.key});

  Future<void> _cancel(BuildContext context, Order order) async {
    final ok = await confirm(
      context,
      title: context.tr('Cancel order?'),
      message: context.tr('Order {no} will be cancelled.', {
        'no': receiptNo(order.id),
      }),
      confirmLabel: context.tr('Cancel order'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    try {
      await context.read<OrderViewModel>().cancel();
      if (context.mounted) showSnack(context, context.tr('Order cancelled.'));
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<OrderViewModel>();
    final order = vm.order;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          order == null
              ? context.tr('Order')
              : order.isCollected
              ? context.tr('Digital receipt')
              : context.tr('Order {no}', {'no': receiptNo(order.id)}),
        ),
      ),
      body: vm.error != null
          ? ErrorView(error: vm.error!)
          : vm.loading
          ? const LoadingView()
          : order == null
          ? EmptyState(
              icon: Icons.search_off,
              title: context.tr('Order not found'),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: order.isCollected
                  ? [ReceiptView(order: order)]
                  : _activeOrder(context, order),
            ),
    );
  }

  List<Widget> _activeOrder(BuildContext context, Order order) {
    final theme = Theme.of(context);
    return [
      if (order.isCancelled)
        Card(
          color: context.colors.errorContainer,
          child: ListTile(
            leading: const Icon(Icons.cancel, color: AppColors.error),
            title: Text(
              context.tr(
                order.wasNotCollected
                    ? 'Cancelled: not collected'
                    : 'This order was cancelled',
              ),
            ),
            subtitle: order.wasNotCollected
                ? Text(
                    context.tr(
                      'It was not collected before the koperasi closed, so the '
                      'items went back on the shelf.',
                    ),
                  )
                : null,
          ),
        )
      else ...[
        _TrackCard(order: order),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Text(
                  context.tr(
                    order.isReady
                        ? 'Ready! Show this QR at the koperasi counter.'
                        : 'Waiting for staff to pack your order.\nYou can show this QR when it is ready.',
                  ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 16),
                if (order.pickupCode != null) ...[
                  QrImageView(
                    data: order.pickupCode!,
                    size: 220,
                    backgroundColor: Colors.white,
                    semanticsLabel: context.tr('Pickup QR code'),
                  ),
                  const SizedBox(height: 8),
                  SelectableText(
                    order.pickupCode!,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      letterSpacing: 6,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    context.tr('Pickup code'),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: () => context.push('/shop'),
                    icon: const Icon(Icons.location_on_outlined),
                    label: Text(context.tr('Where to collect')),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Timeline(order: order),
      ],
      const SizedBox(height: 12),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr('Items'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  OrderStatusPill(order: order),
                ],
              ),
              const SizedBox(height: 8),
              OrderItemsList(order: order),
              const SizedBox(height: 8),
              _PayLine(order: order),
              const SizedBox(height: 6),
              Text(
                (order.noPlasticBag
                        ? '🌱 ${context.tr('No plastic bag.')}'
                        : '') +
                    (order.pointsEarned > 0
                        ? ' ${context.tr('+{points} green points when collected.', {'points': order.pointsEarned})}'
                        : ''),
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
      // Paid at the counter: the staff there cancel it and give the money
      // back.
      if (order.isPending && !order.paidAtCounter) ...[
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error),
          onPressed: context.watch<OrderViewModel>().busy
              ? null
              : () => _cancel(context, order),
          icon: const Icon(Icons.close),
          label: Text(context.tr('Cancel order')),
        ),
      ],
    ];
  }
}

/// "Track order": a headline for where the order is, and Placed ·
/// Preparing · Ready · Collected with the current step glowing.
class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // A cash order waits at "Placed" until it is paid at the counter.
    final step = order.needsCounterPayment
        ? 0
        : order.isPending
        ? 1
        : order.isReady
        ? 2
        : 3;
    final (title, subtitle) = switch (step) {
      0 => (
        'Pay at the counter',
        'Show your pickup QR at the counter and pay. We pack it after that.',
      ),
      1 => ('Preparing at the koperasi', 'Staff will pack your items soon.'),
      2 => (
        'Ready for pick-up',
        'Waiting for you at the counter until closing time.',
      ),
      _ => ('Collected', 'Thank you! Your receipt is in the app.'),
    };
    const labels = ['Placed', 'Preparing', 'Ready', 'Collected'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.tr('Order {no}', {'no': receiptNo(order.id)}),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                OrderStatusPill(order: order),
              ],
            ),
            const SizedBox(height: 6),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              child: Column(
                key: ValueKey(step),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(title),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(context.tr(subtitle), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < labels.length; i++) ...[
                  _StepDot(
                    label: context.tr(labels[i]),
                    done: i < step || step == 3,
                    current: i == step && step < 3,
                  ),
                  if (i < labels.length - 1)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 13),
                        child: _StepLine(filled: i < step),
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({
    required this.label,
    required this.done,
    required this.current,
  });

  final String label;
  final bool done;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final on = context.brand;
    // Gold that is readable as small text on white, brighter in the dark.
    final gold = context.isDark ? AppColors.accent : const Color(0xFF8A6500);
    return SizedBox(
      width: 64,
      child: Column(
        children: [
          SizedBox.square(
            dimension: 28,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (current) _Pulse(color: gold),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  width: current ? 22 : 26,
                  height: current ? 22 : 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done
                        ? on
                        : current
                        ? gold
                        : context.colors.surfaceContainerHighest,
                    border: done || current
                        ? null
                        : Border.all(color: context.colors.outlineVariant),
                  ),
                  child: done
                      ? Icon(
                          Icons.check,
                          size: 16,
                          color: context.colors.onPrimary,
                        )
                      : current
                      ? const Icon(Icons.circle, size: 8, color: Colors.white)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: current || done ? FontWeight.w700 : FontWeight.w500,
              color: current ? gold : null,
            ),
          ),
        ],
      ),
    );
  }
}

/// The line between two steps fills in from the left.
class _StepLine extends StatelessWidget {
  const _StepLine({required this.filled});
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 3,
      decoration: BoxDecoration(
        color: context.colors.outlineVariant,
        borderRadius: BorderRadius.circular(2),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: filled ? 1 : 0),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: t,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.brand,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ),
    );
  }
}

/// A soft ring that keeps growing and fading around the current step.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});
  final Color color;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        return Container(
          width: 22 + 14 * t,
          height: 22 + 14 * t,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: 0.35 * (1 - t)),
          ),
        );
      },
    );
  }
}

/// "Pick-up progress": when each step happened.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = <(String, String, bool)>[
      (
        'Order placed',
        order.createdAt == null
            ? context.tr('Just now')
            : formatDateTime(order.createdAt!),
        true,
      ),
      (
        'Preparing at the koperasi',
        order.needsCounterPayment
            ? context.tr('Waiting for your payment at the counter')
            : order.isPending
            ? context.tr('Staff are packing your items')
            : context.tr('Packed'),
        !order.needsCounterPayment,
      ),
      (
        'Ready for pick-up',
        order.readyAt == null ? '' : formatDateTime(order.readyAt!),
        order.readyAt != null,
      ),
      (
        'Collected',
        order.collectedAt == null ? '' : formatDateTime(order.collectedAt!),
        order.isCollected,
      ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Pick-up progress'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < entries.length; i++)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      children: [
                        Icon(
                          entries[i].$3 ? Icons.circle : Icons.circle_outlined,
                          size: 12,
                          color: entries[i].$3
                              ? context.brand
                              : context.colors.outline,
                        ),
                        if (i < entries.length - 1)
                          Expanded(
                            child: Container(
                              width: 2,
                              color: context.colors.outlineVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr(entries[i].$1),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: entries[i].$3
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: entries[i].$3
                                    ? null
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            if (entries[i].$2.isNotEmpty)
                              Text(
                                entries[i].$2,
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// How it is paid: "Paid with Visa •••• 4242" (in the app; refunded if
/// the order was cancelled), "Paid with Cash" (at the counter before
/// packing), or "Pay by Cash at the counter first".
class _PayLine extends StatelessWidget {
  const _PayLine({required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) {
    final pay = order.payWith ?? PaymentMethod.cash;
    final style = payStyleOf(pay);
    final label = order.paymentLabel ?? '';
    final text = order.paidAtCounter
        ? (order.isCancelled
              ? context.tr('Paid at the counter: get your money back there')
              : context.tr('Paid with {method}', {
                  'method': context.tr(
                    PaymentMethod.label(order.paymentMethod),
                  ),
                }))
        : !order.paidInApp
        ? context.tr(
            order.needsCounterPayment
                ? 'Pay by {method} at the counter first'
                : 'Pay by {method} at the counter',
            {'method': context.tr(PaymentMethod.choiceLabel(pay))},
          )
        : order.isCancelled
        ? (order.paidFromWallet
              ? context.tr('Refunded to your wallet')
              : context.tr('Refunded to {method} (test mode)', {
                  'method': label,
                }))
        : context.tr('Paid with {method}', {
            'method': order.paidFromWallet
                ? context.tr('your SmartShop wallet')
                : label,
          });
    final points = order.pointsUsed > 0
        ? context.tr('{points} green points: −{amount}', {
            'points': order.pointsUsed,
            'amount': formatRM(order.pointsDiscountSen),
          })
        : null;
    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: order.isPaid ? context.eco : null,
            gradient: order.isPaid
                ? null
                : LinearGradient(colors: style.colors),
          ),
          child: Icon(
            order.isPaid ? Icons.check_rounded : style.icon,
            size: 16,
            color: Colors.white,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            [text, ?points].join('\n'),
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: order.isPaid ? FontWeight.w700 : null),
          ),
        ),
      ],
    );
  }
}
