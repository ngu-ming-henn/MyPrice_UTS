import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../../models/payment.dart';
import '../../viewmodels/wallet_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/payment_widgets.dart';

/// "Payment methods": the cards saved on this phone, to pay in the app.
/// Add one, or remove one.
class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});

  Future<void> _remove(BuildContext context, SavedCard card) async {
    final ok = await confirm(
      context,
      title: context.tr('Remove {card}?', {'card': card.label}),
      message: context.tr('You can add it again any time.'),
      confirmLabel: context.tr('Remove'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await context.read<WalletViewModel>().removeCard(card.token);
  }

  @override
  Widget build(BuildContext context) {
    final cards = context.watch<WalletViewModel>().cards;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Payment methods'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/cards/add'),
        icon: const Icon(Icons.add_card_rounded),
        label: Text(context.tr('Add a card')),
      ),
      body: cards.isEmpty
          ? EmptyState(
              icon: Icons.credit_card_off_outlined,
              title: context.tr('No saved cards'),
              message: context.tr(
                'Add a card to pay for pre-orders in the app.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
              children: [
                for (final (i, card) in cards.indexed)
                  FadeSlideIn(
                    delay: stagger(i, stepMs: 80),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SavedCardView.of(card),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  card.isExpired(DateTime.now())
                                      ? context.tr('{card} · expired', {
                                          'card': card.label,
                                        })
                                      : context.tr('{card} · expires {date}', {
                                          'card': card.label,
                                          'date': card.expiry,
                                        }),
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _remove(context, card),
                                icon: const Icon(Icons.delete_outline),
                                label: Text(context.tr('Remove')),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                Text(
                  context.tr(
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
