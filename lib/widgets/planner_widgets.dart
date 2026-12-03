import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/budget_plan.dart';
import 'product_widgets.dart';

// Cards shared by the AI Budget Planner and the voice assistant.

/// What the AI read from the wishes, so the student can check it:
/// likes, "no ..." words, the price limit, typos and unknown words.
class UnderstoodCard extends StatelessWidget {
  const UnderstoodCard({
    super.key,
    required this.wishes,
    required this.unmatched,
    this.extraLines = const [],
  });

  final Wishes wishes;
  final List<String> unmatched;

  /// Shown first, e.g. the budget the voice assistant heard.
  final List<String> extraLines;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = [
      ...extraLines,
      if (wishes.prefer.isNotEmpty)
        '❤️ ${context.tr('Likes: {words}', {'words': wishes.prefer.join(', ')})}',
      if (wishes.avoid.isNotEmpty)
        '🚫 ${context.tr('Leaves out: {words}', {'words': wishes.avoid.join(', ')})}',
      if (wishes.maxItemPriceSen != null)
        '💰 ${context.tr('Up to {price} per item', {'price': formatRM(wishes.maxItemPriceSen!)})}',
      if (wishes.cheap) '💰 ${context.tr('Cheaper items first')}',
      for (final MapEntry(key: typed, value: word) in wishes.fixed.entries)
        '✏️ ${context.tr('Read "{typed}" as "{word}"', {'typed': typed, 'word': word})}',
      if (unmatched.isNotEmpty)
        '❓ ${context.tr('No product matched: {words}. Staff will see it.', {'words': unmatched.join(', ')})}',
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '✨ ${context.tr('AI understood')}',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(line, style: theme.textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}

class ComboCard extends StatelessWidget {
  const ComboCard({
    super.key,
    required this.combo,
    required this.rank,
    required this.wishes,
    required this.onPreorder,
  });

  final Combo combo;
  final int rank;
  final Wishes wishes;
  final VoidCallback onPreorder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final best = rank == 1;
    return Card(
      shape: best
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: context.brand, width: 1.5),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              (best ? '⭐ ' : '') +
                  context.tr('Combo {rank} — {total}', {
                    'rank': rank,
                    'total': formatRM(combo.totalSen),
                  }) +
                  (best ? ' (${context.tr('Best for you')})' : ''),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            for (final p in combo.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    ProductImage(product: p, size: 36, radius: 10),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        p.name +
                            (p.isOnSaveFood
                                ? '  🍞 ${context.tr('Save Food')}'
                                : ''),
                      ),
                    ),
                    if (wishes.likes(p))
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Text('❤️'),
                      ),
                    Text(formatRM(p.effectivePriceSen)),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            best
                ? FilledButton.icon(
                    onPressed: onPreorder,
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: Text(context.tr('Pre-order this combo')),
                  )
                : OutlinedButton.icon(
                    onPressed: onPreorder,
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: Text(context.tr('Pre-order this combo')),
                  ),
          ],
        ),
      ),
    );
  }
}
