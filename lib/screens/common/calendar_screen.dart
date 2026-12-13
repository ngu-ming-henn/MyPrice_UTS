import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/campus_calendar.dart';
import '../../viewmodels/common/calendar_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/festive.dart';
import '../../widgets/motion.dart';

/// 📅 Campus calendar: the UTS academic calendar (classes, breaks,
/// revision, exams) with Sarawak's festivals and public holidays, from
/// today on. Days the koperasi is closed, and the specials for exam weeks
/// and festivals, are marked ([CalendarViewModel]).
class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<CalendarViewModel>();
    final theme = Theme.of(context);
    final months = vm.months;
    final exams = vm.nextExams;
    final festival = vm.nextFestival;
    var i = 0;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Campus calendar'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          // How long until the next exams and the next festival.
          Row(
            children: [
              if (exams != null)
                Expanded(
                  child: _Countdown(
                    emoji: exams.emoji,
                    title: context.tr('Final exams'),
                    days: exams.span.daysUntil(vm.now),
                    colors: const [Color(0xFF283593), Color(0xFF4527A0)],
                  ),
                ),
              if (exams != null && festival != null) const SizedBox(width: 10),
              if (festival != null)
                Expanded(
                  child: _Countdown(
                    emoji: festival.emoji,
                    title: context.tr(festival.title),
                    days: festival.span.daysUntil(vm.now),
                    colors:
                        festiveLooks[festival.occasion]?.colors ??
                        const [Color(0xFF00695C), Color(0xFF004D40)],
                  ),
                ),
            ],
          ),
          if (vm.today.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              context.tr('Today: {what}', {
                'what': vm.today.map((d) => context.tr(d.title)).join(' · '),
              }),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          for (final (month, dates) in months) ...[
            SectionHeader(title: dateFormat('MMMM yyyy').format(month)),
            for (final d in dates)
              FadeSlideIn(
                delay: stagger(i++ % 8, stepMs: 40),
                child: _DateRow(
                  date: d,
                  now: vm.isNow(d),
                  deals: d.occasion == null ? 0 : vm.dealsFor(d.occasion!),
                ),
              ),
          ],
          const SizedBox(height: 16),
          Text(
            context.tr(
              'From the UTS Academic Calendar for Undergraduates, Session '
              '2026/2027 (uts.edu.my), and the Sarawak public holidays 2027. '
              'Dates marked ~ follow the moon and may move a day.',
            ),
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({
    required this.emoji,
    required this.title,
    required this.days,
    required this.colors,
  });

  final String emoji;
  final String title;
  final int days;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const white = Colors.white;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(height: 6),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: white,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            days <= 0
                ? context.tr('Now')
                : context.tr('in {days} day(s)', {'days': days}),
            style: theme.textTheme.headlineSmall?.copyWith(
              color: white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// One date: a day block, what it is, closed / specials / now.
class _DateRow extends StatelessWidget {
  const _DateRow({required this.date, required this.now, required this.deals});

  final CampusDate date;
  final bool now;
  final int deals;

  Color _colour(BuildContext context) => switch (date.kind) {
    CampusDateKind.exams || CampusDateKind.revision => const Color(0xFF3949AB),
    CampusDateKind.rest => const Color(0xFF00897B),
    CampusDateKind.classes => const Color(0xFF546E7A),
    CampusDateKind.registration => const Color(0xFFB7791F),
    CampusDateKind.festival =>
      festiveLooks[date.occasion]?.colors.first ?? AppColors.accent,
    CampusDateKind.holiday => const Color(0xFFC62828),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colour = _colour(context);
    final kind = switch (date.kind) {
      CampusDateKind.registration => 'UTS registration',
      CampusDateKind.classes => 'UTS classes',
      CampusDateKind.rest => 'UTS break',
      CampusDateKind.revision => 'UTS revision week',
      CampusDateKind.exams => 'UTS exams',
      CampusDateKind.festival => 'Festival',
      CampusDateKind.holiday => 'Public holiday',
    };
    final details = [
      context.tr(kind),
      '${date.tentative ? '~' : ''}${formatDayRange(date.span.start, date.span.end)}',
      if (date.publicHoliday) context.tr('koperasi closed'),
      if (date.note case final note?) context.tr(note),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: now
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colour, width: 2),
            )
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: deals > 0
            ? () => context.push('/products?occasion=${date.occasion!.id}')
            : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // The first day, as on a desk calendar.
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: colour.withValues(alpha: context.isDark ? 0.3 : 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    Text(
                      '${date.span.start.day}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: context.isDark ? Colors.white : colour,
                      ),
                    ),
                    Text(
                      dateFormat('MMM').format(date.span.start),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${date.emoji} ${context.tr(date.title)}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(details, style: theme.textTheme.bodySmall),
                    if (deals > 0 || now) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (now)
                            Pill(
                              label: context.tr('Now'),
                              color: colour,
                              icon: Icons.circle,
                            ),
                          if (deals > 0)
                            Pill(
                              label: context.tr('{count} specials', {
                                'count': deals,
                              }),
                              color: AppColors.accent,
                              textColor: AppColors.textOnAccent,
                              icon: Icons.local_offer_rounded,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (deals > 0) const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
