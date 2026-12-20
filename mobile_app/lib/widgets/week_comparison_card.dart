import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme.dart';
import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/money.dart';

/// "Campus weeks compared": profit per day for each kind of campus week,
/// against a normal week, from the closed days (Campus calendar page).
class WeekComparisonCard extends StatelessWidget {
  const WeekComparisonCard({super.key, required this.weeks});
  final WeekComparison weeks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (weeks.byType.length < 2) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.calendar_month),
          title: Text(
            context.tr(
              'Mark exam weeks and semester breaks below, and close the shop '
              'every day, to compare them here.',
            ),
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final s in weeks.byType)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(_weekIcon(s.type), size: 20, color: context.brand),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr(WeekType.label(s.type)),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            context.tr('{days} days · sales {sales}/day', {
                              'days': s.days,
                              'sales': formatRM(s.salesPerDaySen),
                            }),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          context.tr('{profit}/day', {
                            'profit': formatRM(s.profitPerDaySen),
                          }),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (weeks.changePct(s) != null)
                          Text(
                            context.tr('{pct}% vs normal', {
                              'pct': _signed(weeks.changePct(s)!),
                            }),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: weeks.changePct(s)! < 0
                                  ? AppColors.error
                                  : context.eco,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            Text(
              context.tr('Average profit per open day, from the closed days.'),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

String _signed(int n) => n > 0 ? '+$n' : '$n';

IconData _weekIcon(String type) => switch (type) {
  WeekType.exam => Icons.edit_note,
  WeekType.semesterBreak => Icons.beach_access,
  WeekType.event => Icons.celebration,
  _ => Icons.calendar_view_week,
};
