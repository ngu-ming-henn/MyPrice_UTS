import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/payment.dart';
import '../../models/wallet.dart';
import '../../viewmodels/wallet_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/pay_sheets.dart';

/// 👛 Wallet: the SmartShop wallet's balance (top it up by card, TNG
/// eWallet or DuitNow QR, pay orders with it), the green points (100 =
/// RM 1.00 off at checkout) and the history ([WalletViewModel]).
class WalletScreen extends StatelessWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final wallet = context.watch<WalletViewModel>();
    final theme = Theme.of(context);
    final moves = wallet.moves;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Wallet'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          FadeSlideIn(
            child: _BalanceCard(
              balanceSen: wallet.balanceSen,
              testMode: wallet.testMode,
              onTopUp: () => showTopUp(context),
            ),
          ),
          const SizedBox(height: 12),
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: _PointsCard(
              points: wallet.greenPoints,
              onMore: () => context.push('/points'),
            ),
          ),
          SectionHeader(title: context.tr('History')),
          if (moves.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                context.tr('No top-ups or payments yet.'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final (i, m) in moves.indexed) ...[
                    if (i > 0) const Divider(height: 1, indent: 64),
                    _MoveTile(move: m),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Top up the wallet: pick an amount and how to pay; the payment sheet
/// (card, TNG eWallet or DuitNow QR) takes the money.
Future<void> showTopUp(BuildContext context) async {
  final wallet = context.read<WalletViewModel>();
  final choice = await showModalBottomSheet<(int, String)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _TopUpSheet(),
  );
  if (choice == null || !context.mounted) return;
  final (amount, method) = choice;
  PaymentReceipt? paid;
  switch (method) {
    case PaymentMethod.card:
      final cards = wallet.cards;
      if (cards.isEmpty) {
        await context.push('/cards/add');
        return;
      }
      paid = await payWithCard(
        context,
        wallet: wallet,
        card: cards.first,
        amountSen: amount,
      );
    case PaymentMethod.ewallet:
      paid = await payWithEwallet(
        context,
        wallet: wallet,
        amountSen: amount,
        topUp: true,
      );
    default:
      paid = await payByDuitNow(context, wallet: wallet, amountSen: amount);
  }
  if (paid == null || !context.mounted) return;
  try {
    await wallet.topUp(amount, paid);
    if (context.mounted) {
      showSnack(
        context,
        context.tr('{amount} added to your wallet', {
          'amount': formatRM(amount),
        }),
      );
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

class _TopUpSheet extends StatefulWidget {
  const _TopUpSheet();

  @override
  State<_TopUpSheet> createState() => _TopUpSheetState();
}

class _TopUpSheetState extends State<_TopUpSheet> {
  static const _amounts = [500, 1000, 2000, 5000, 10000];
  int _amount = 2000;
  String _method = PaymentMethod.ewallet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wallet = context.watch<WalletViewModel>();
    final methods = [
      (
        PaymentMethod.card,
        Icons.credit_card_rounded,
        wallet.cards.isEmpty
            ? context.tr('Card (add one first)')
            : wallet.cards.first.label,
      ),
      (
        PaymentMethod.ewallet,
        Icons.account_balance_wallet_rounded,
        context.tr('TNG eWallet'),
      ),
      (PaymentMethod.qr, Icons.qr_code_2_rounded, context.tr('DuitNow QR')),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Top up your wallet'),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in _amounts)
                  ChoiceChip(
                    label: Text(formatRM(a)),
                    selected: a == _amount,
                    onSelected: (_) => setState(() => _amount = a),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              context.tr('Pay with'),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            RadioGroup<String>(
              groupValue: _method,
              onChanged: (v) => setState(() => _method = v ?? _method),
              child: Column(
                children: [
                  for (final (method, icon, label) in methods)
                    RadioListTile<String>(
                      value: method,
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(icon),
                      title: Text(label),
                    ),
                ],
              ),
            ),
            if (wallet.testMode)
              Text(
                context.tr('Test mode: no real money moves.'),
                style: theme.textTheme.bodySmall,
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => Navigator.pop(context, (_amount, _method)),
                icon: const Icon(Icons.add_rounded),
                label: Text(
                  context.tr('Top up {amount}', {'amount': formatRM(_amount)}),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({
    required this.balanceSen,
    required this.testMode,
    required this.onTopUp,
  });

  final int balanceSen;
  final bool testMode;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const white = Colors.white;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, Color(0xFF3949AB)],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.wallet_rounded, color: AppColors.accent),
              const SizedBox(width: 8),
              Text(
                context.tr('SmartShop wallet'),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              if (testMode)
                Text(
                  context.tr('TEST MODE'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: white.withValues(alpha: 0.75),
                    letterSpacing: 1.4,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            context.tr('Balance'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: white.withValues(alpha: 0.8),
            ),
          ),
          CountUp(
            value: balanceSen,
            format: formatRM,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: white,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Pay pre-orders in one tap.'),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: white,
                  foregroundColor: AppColors.primary,
                ),
                onPressed: onTopUp,
                icon: const Icon(Icons.add_rounded),
                label: Text(context.tr('Top up')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.points, required this.onMore});
  final int points;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onMore,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: context.eco.withValues(alpha: 0.15),
                child: Icon(Icons.eco, color: context.eco),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('{points} green points', {'points': points}),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      context.tr(
                        'Worth {amount} off. Use them at checkout: 100 points '
                        '= RM 1.00.',
                        {'amount': formatRM(pointsDiscountSen(points))},
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoveTile extends StatelessWidget {
  const _MoveTile({required this.move});
  final WalletMove move;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final no = move.orderId == null ? '' : receiptNo(move.orderId!);
    final (icon, title) = switch (move.kind) {
      WalletMoveKind.topUp => (
        Icons.add_circle_outline,
        context.tr('Top-up · {via}', {'via': move.label}),
      ),
      WalletMoveKind.refund => (
        Icons.undo_rounded,
        context.tr('Refund · order {no}', {'no': no}),
      ),
      _ => (Icons.shopping_bag_outlined, context.tr('Order {no}', {'no': no})),
    };
    final money = move.amountSen >= 0;
    return ListTile(
      onTap: move.orderId == null
          ? null
          : () => context.push('/order/${move.orderId}'),
      leading: CircleAvatar(
        backgroundColor: (money ? context.eco : context.brand).withValues(
          alpha: 0.12,
        ),
        child: Icon(icon, color: money ? context.eco : context.brand),
      ),
      title: Text(title),
      subtitle: Text(formatDateTime(move.at)),
      trailing: Text(
        '${money ? '+' : '−'}${formatRM(move.amountSen.abs())}',
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: money ? context.eco : null,
        ),
      ),
    );
  }
}
