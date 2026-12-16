import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/payment.dart';
import '../../models/wallet.dart';
import 'wallet_screen.dart';
import '../../viewmodels/cart_view_model.dart';
import '../../viewmodels/student/checkout_view_model.dart';
import '../../viewmodels/wallet_view_model.dart';
import '../../widgets/brand.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/pay_sheets.dart';
import '../../widgets/payment_widgets.dart';
import '../../widgets/product_widgets.dart';

/// Cart & Checkout: items, "No plastic bag", where to pick up, how you
/// pay (in the app now, or cash at the counter before it is packed), then
/// place the pre-order. The cart is [CartViewModel]; placing the order is
/// [CheckoutViewModel].
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  /// The saved card to pay with: the one picked, else the newest.
  static SavedCard? _card(List<SavedCard> cards, String? token) {
    for (final c in cards) {
      if (c.token == token) return c;
    }
    return cards.isEmpty ? null : cards.first;
  }

  Future<void> _addCard(BuildContext context) async {
    final card = await context.push<SavedCard>('/cards/add');
    if (card != null && context.mounted) {
      context.read<CheckoutViewModel>().chooseCard(card.token);
    }
  }

  Future<void> _placeOrder(BuildContext context, SavedCard? card) async {
    final vm = context.read<CheckoutViewModel>();
    // The discount they see now is the one they pay with (paying can take
    // a while, and the points could change meanwhile).
    final points = vm.pointsToUse;
    PaymentReceipt? paid;
    if (vm.payWith == PaymentMethod.wallet) {
      // Paid from the wallet together with the order; top up if short.
      if (vm.walletShort) return showTopUp(context);
    } else if (vm.paysInApp) {
      // Pay first (the payment company's screens), then place the order.
      final wallet = context.read<WalletViewModel>();
      final amount = vm.toPaySen;
      if (vm.payWith == PaymentMethod.card) {
        if (card == null) return _addCard(context);
        paid = await payWithCard(
          context,
          wallet: wallet,
          card: card,
          amountSen: amount,
        );
      } else {
        paid = await payWithEwallet(context, wallet: wallet, amountSen: amount);
      }
      if (paid == null || !context.mounted) return;
    }
    // Cash: placed now, paid at the counter before it is packed.
    try {
      final result = await vm.placeOrder(paid: paid, pointsUsed: points);
      if (result == null || !context.mounted) return;
      if (!result.synced) {
        showSnack(
          context,
          context.tr(
            'Saved offline. It will be sent when you are back online.',
          ),
        );
      }
      context.pushReplacement('/order-placed/${result.orderId}');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartViewModel>();
    final checkout = context.watch<CheckoutViewModel>();
    final theme = Theme.of(context);
    final wallet = context.watch<WalletViewModel>();
    final cards = wallet.cards;
    final card = _card(cards, checkout.cardToken);
    final total = formatRM(checkout.toPaySen);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(cart.isEmpty ? 'Cart' : 'Checkout')),
      ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: GradientButton(
                  label: !checkout.paysInApp
                      ? context.tr('Place pre-order · {total}', {
                          'total': total,
                        })
                      : checkout.payWith == PaymentMethod.wallet
                      ? (checkout.walletShort
                            ? context.tr('Top up your wallet')
                            : context.tr('Pay {total} from wallet', {
                                'total': total,
                              }))
                      : checkout.payWith == PaymentMethod.card && card == null
                      ? context.tr('Add a card to pay')
                      : context.tr('Pay {total} & place pre-order', {
                          'total': total,
                        }),
                  icon: checkout.paysInApp
                      ? Icons.lock_rounded
                      : Icons.check_rounded,
                  busy: checkout.busy,
                  onPressed: () => _placeOrder(context, card),
                ),
              ),
            ),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_cart_outlined,
              title: context.tr('Your cart is empty'),
              message: context.tr('Scan or search for products to pre-order.'),
              action: FilledButton(
                onPressed: () => context.go('/home'),
                child: Text(context.tr('Browse products')),
              ),
            )
          : Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    _SectionTitle(
                      context.tr('Your order'),
                      trailing: context.tr('{count} items', {
                        'count': cart.itemCount,
                      }),
                    ),
                    for (final (i, line) in cart.lines.indexed)
                      FadeSlideIn(
                        delay: stagger(i, stepMs: 50),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _CartLine(line: line),
                        ),
                      ),
                    Card(
                      child: SwitchListTile(
                        value: cart.noPlasticBag,
                        onChanged: cart.setNoPlasticBag,
                        secondary: Icon(Icons.eco, color: context.eco),
                        title: Text(context.tr('No plastic bag')),
                        subtitle: Text(
                          context.tr(
                            'Bring your own bag and earn +{points} green points',
                            {'points': AppRules.pointsNoPlasticBag},
                          ),
                        ),
                      ),
                    ),
                    _SectionTitle(context.tr('Pick up')),
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: context.colors.primaryContainer,
                          child: Icon(
                            Icons.storefront_rounded,
                            color: context.colors.onPrimaryContainer,
                          ),
                        ),
                        title: Text(context.tr('UTS Koperasi counter')),
                        subtitle: Text(
                          context.tr(
                            'We tell you when it is packed. Show your QR to '
                            'collect.',
                          ),
                        ),
                        trailing: TextButton(
                          onPressed: () => context.push('/shop'),
                          child: Text(context.tr('Map')),
                        ),
                      ),
                    ),
                    // Green points: 100 = RM 1.00 off.
                    if (usablePoints(checkout.availablePoints, cart.totalSen) >
                        0)
                      Card(
                        child: SwitchListTile(
                          value: checkout.usePoints,
                          onChanged: checkout.setUsePoints,
                          secondary: Icon(
                            Icons.redeem_rounded,
                            color: context.eco,
                          ),
                          title: Text(
                            context.tr('Use {points} green points', {
                              'points': usablePoints(
                                checkout.availablePoints,
                                cart.totalSen,
                              ),
                            }),
                          ),
                          subtitle: Text(
                            context.tr(
                              '−{amount} off · you have {have} points '
                              '(100 = RM 1.00)',
                              {
                                'amount': formatRM(
                                  pointsDiscountSen(
                                    usablePoints(
                                      checkout.availablePoints,
                                      cart.totalSen,
                                    ),
                                  ),
                                ),
                                'have': checkout.availablePoints,
                              },
                            ),
                          ),
                        ),
                      ),
                    _SectionTitle(context.tr('How will you pay?')),
                    PaymentChoice(
                      value: checkout.payWith,
                      onChanged: checkout.choosePayment,
                      totalSen: checkout.toPaySen,
                      walletSen: checkout.walletSen,
                      cards: cards,
                      cardToken: card?.token,
                      onCard: checkout.chooseCard,
                      onAddCard: () => _addCard(context),
                      testMode: wallet.testMode,
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            _summaryRow(context, 'Items', '${cart.itemCount}'),
                            if (cart.saveFoodSavingsSen > 0)
                              _summaryRow(
                                context,
                                '🏷️ Deal savings',
                                '-${formatRM(cart.saveFoodSavingsSen)}',
                              ),
                            _summaryRow(
                              context,
                              '🌱 Green points to earn',
                              '+${cart.pointsPreview}',
                            ),
                            if (checkout.pointsDiscount > 0)
                              _summaryRow(
                                context,
                                '🎁 Green points discount',
                                '-${formatRM(checkout.pointsDiscount)}',
                              ),
                            const Divider(height: 24),
                            _summaryRow(
                              context,
                              checkout.pointsDiscount > 0 ? 'To pay' : 'Total',
                              formatRM(checkout.toPaySen),
                              bold: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      checkout.paysInApp
                          ? context.tr(
                              'You pay now. Staff pack paid orders; show your '
                              'pickup QR to collect.',
                            )
                          : context.tr(
                              'Pay at the counter first: staff pack your '
                              'order after you pay.',
                            ),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                // "Placing your order…" over a blurred page.
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: !checkout.busy,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: checkout.busy
                          ? const _PlacingOverlay()
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _summaryRow(
    BuildContext context,
    String label,
    String value, {
    bool bold = false,
  }) {
    final theme = Theme.of(context);
    final style = bold
        ? theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)
        : theme.textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(context.tr(label), style: style)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.line});
  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final cart = context.read<CartViewModel>();
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ProductImage(product: line.product, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    context.tr('{price} each', {
                          'price': formatRM(line.unitPriceSen),
                        }) +
                        (line.isSaveFood ? ' · 🏷️ ${context.tr('Deal')}' : ''),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  QtyStepper(
                    value: line.qty,
                    min: 0,
                    max: line.product.stock,
                    onChanged: (v) => cart.setQty(line.product.barcode, v),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatRM(line.lineTotalSen),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: context.tr('Remove'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => cart.remove(line.product.barcode),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Blurs the page while the order is sent.
class _PlacingOverlay extends StatelessWidget {
  const _PlacingOverlay();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: ColoredBox(
        color: theme.colorScheme.surface.withValues(alpha: 0.45),
        child: Center(
          child: Container(
            padding: const EdgeInsets.fromLTRB(36, 28, 36, 24),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.15),
                  blurRadius: 30,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CupertinoActivityIndicator(radius: 20),
                const SizedBox(height: 16),
                Text(
                  context.tr('Placing your order…'),
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
