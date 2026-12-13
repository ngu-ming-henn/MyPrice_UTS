import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../l10n/strings.dart';
import 'payment_widgets.dart';

/// "How did they pay?" when staff take the money (counter sale, pickup), as
/// a sheet with a big button for each way. [suggested] is what the student
/// picked at checkout: it is marked and listed first. Returns a
/// PaymentMethod; null for Back. Close shop counts only the cash in the
/// drawer, so this choice matters.
Future<String?> askPayment(
  BuildContext context, {
  required String title,
  required String message,
  String? suggested,
}) {
  final methods = [
    ?suggested,
    for (final m in PaymentMethod.all)
      if (m != suggested) m,
  ];
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(message, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 16),
              for (final m in methods)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _MethodButton(
                    method: m,
                    suggested: m == suggested,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      Navigator.pop(ctx, m);
                    },
                  ),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(context.tr('Back')),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _MethodButton extends StatelessWidget {
  const _MethodButton({
    required this.method,
    required this.suggested,
    required this.onTap,
  });

  final String method;
  final bool suggested;
  final VoidCallback onTap;

  static const _hints = {
    PaymentMethod.cash: 'Into the cash drawer',
    PaymentMethod.qr: 'TNG eWallet, Boost, GrabPay or a bank app',
    PaymentMethod.card: 'Debit or credit card on the terminal',
  };

  @override
  Widget build(BuildContext context) {
    final style = payStyleOf(method);
    final theme = Theme.of(context);
    return Material(
      color: suggested
          ? style.colors[1].withValues(alpha: 0.1)
          : theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: suggested ? style.colors[1] : theme.colorScheme.outlineVariant,
          width: suggested ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: LinearGradient(colors: style.colors),
                ),
                child: Icon(style.icon, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(PaymentMethod.label(method)),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      context.tr(_hints[method]!),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (suggested)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: style.colors.first,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    context.tr("Student's choice"),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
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
