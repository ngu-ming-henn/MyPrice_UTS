import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/campus_calendar.dart';
import '../viewmodels/settings_view_model.dart';
import 'ai_widgets.dart';
import 'motion.dart';

/// How the app dresses up for a festival: its colours, what falls from
/// the top of Home, the greeting and the robot's hat.
class FestiveLook {
  const FestiveLook({
    required this.greeting,
    required this.colors,
    required this.particles,
    required this.hat,
  });

  /// English (translated with tr).
  final String greeting;

  /// Dark enough for white text.
  final List<Color> colors;
  final List<String> particles;
  final MascotHat hat;
}

const festiveLooks = <Occasion, FestiveLook>{
  Occasion.christmas: FestiveLook(
    greeting: 'Merry Christmas!',
    colors: [Color(0xFFC62828), Color(0xFF1B5E20)],
    particles: ['❄️', '❄️', '⭐', '🎁'],
    hat: MascotHat.santa,
  ),
  Occasion.chineseNewYear: FestiveLook(
    greeting: 'Gong Xi Fa Cai!',
    colors: [Color(0xFFD32F2F), Color(0xFF8E0000)],
    particles: ['🧧', '🏮', '🍊', '✨'],
    hat: MascotHat.cny,
  ),
  Occasion.hariRaya: FestiveLook(
    greeting: 'Selamat Hari Raya Aidilfitri!',
    colors: [Color(0xFF1B5E20), Color(0xFF0D3B1E)],
    particles: ['🌙', '⭐', '✨'],
    hat: MascotHat.songkok,
  ),
  Occasion.gawai: FestiveLook(
    greeting: 'Selamat Hari Gawai! Gayu Guru Gerai Nyamai',
    colors: [Color(0xFFB23A1C), Color(0xFF3E2723)],
    particles: ['🌾', '🪶', '✨'],
    hat: MascotHat.gawai,
  ),
  Occasion.merdeka: FestiveLook(
    greeting: 'Selamat Hari Merdeka!',
    colors: [Color(0xFF0D1A6B), Color(0xFFB71C1C)],
    particles: ['🇲🇾', '⭐', '✨'],
    hat: MascotHat.merdeka,
  ),
  Occasion.deepavali: FestiveLook(
    greeting: 'Happy Deepavali!',
    colors: [Color(0xFF6A1B9A), Color(0xFFBF360C)],
    particles: ['🪔', '✨', '🌼'],
    hat: MascotHat.deepavali,
  ),
};

/// The festival the app is dressed for: the one picked to preview in
/// Settings, else today's (null: none today, or turned off).
Occasion? festiveNow(BuildContext context) {
  var mode = SettingsViewModel.festiveAuto;
  try {
    mode = context.watch<SettingsViewModel>().festiveMode;
  } on ProviderNotFoundException {
    // A screen shown on its own (tests): by the date.
  }
  if (mode == SettingsViewModel.festiveOff) return null;
  final preview = Occasion.byId(mode);
  if (preview != null && preview.isFestival) return preview;
  return festivalOn(DateTime.now());
}

/// The robot's hat today (null: none).
MascotHat? festiveHat(BuildContext context) =>
    festiveLooks[festiveNow(context)]?.hat;

/// Things drifting down (snowflakes, lanterns, moons...), slowly swaying.
/// Decoration only: taps go through, and nothing moves when the phone asks
/// for less motion.
class FestiveParticles extends StatefulWidget {
  const FestiveParticles({super.key, required this.particles, this.count = 14});

  final List<String> particles;
  final int count;

  @override
  State<FestiveParticles> createState() => _FestiveParticlesState();
}

class _FestiveParticlesState extends State<FestiveParticles>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  );
  late final List<_Flake> _flakes = () {
    final random = math.Random(7);
    return [
      for (var i = 0; i < widget.count; i++)
        _Flake(
          emoji: widget.particles[i % widget.particles.length],
          x: random.nextDouble(),
          phase: random.nextDouble(),
          speed: 0.6 + random.nextDouble() * 0.8,
          size: 12 + random.nextDouble() * 10,
          sway: 8 + random.nextDouble() * 14,
        ),
    ];
  }();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _fall.stop();
    } else if (!_fall.isAnimating) {
      _fall.repeat();
    }
  }

  @override
  void dispose() {
    _fall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _FlakePainter(_flakes, _fall),
          ),
        ),
      ),
    );
  }
}

class _Flake {
  _Flake({
    required this.emoji,
    required this.x,
    required this.phase,
    required this.speed,
    required this.size,
    required this.sway,
  });
  final String emoji;
  final double x;
  final double phase;
  final double speed;
  final double size;
  final double sway;
  late final TextPainter painter = TextPainter(
    text: TextSpan(
      text: emoji,
      style: TextStyle(fontSize: size),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
}

class _FlakePainter extends CustomPainter {
  _FlakePainter(this.flakes, this.fall) : super(repaint: fall);
  final List<_Flake> flakes;
  final Animation<double> fall;

  @override
  void paint(Canvas canvas, Size size) {
    for (final f in flakes) {
      final t = (fall.value * f.speed + f.phase) % 1;
      final y = -f.size + t * (size.height + f.size * 2);
      final x =
          f.x * size.width + math.sin((t * 4 + f.phase) * math.pi) * f.sway;
      // Fade in at the top, out towards the bottom.
      final fade = (t < 0.1 ? t / 0.1 : 1 - math.max(0, t - 0.6) / 0.4).clamp(
        0.0,
        1.0,
      );
      canvas.saveLayer(
        Rect.fromLTWH(x - f.size, y - f.size, f.size * 3, f.size * 3),
        Paint()..color = Colors.white.withValues(alpha: 0.6 * fade),
      );
      f.painter.paint(canvas, Offset(x, y));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FlakePainter old) => false;
}

/// The season on Home: a festive card while a festival is on (its
/// greeting, things falling, and its specials), the exam-weeks card while
/// exams are on, else what is coming up next. [dealCounts]: deals on now
/// for each occasion.
class SeasonBanner extends StatelessWidget {
  const SeasonBanner({super.key, required this.dealCounts});

  final Map<Occasion, int> dealCounts;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final festival = festiveNow(context);
    final cards = <Widget>[
      if (festival != null) _festivalCard(context, festival, now),
      if (occasionIsOn(Occasion.exams, now)) _examsCard(context, now),
    ];
    if (cards.isEmpty) return _comingUp(context, now);
    return Column(
      children: [
        for (final card in cards)
          Padding(padding: const EdgeInsets.only(top: 10), child: card),
      ],
    );
  }

  /// "until 26 Dec" for [occasion]'s current window.
  String _until(BuildContext context, Occasion occasion, DateTime now) {
    final w = windowOf(occasion, now);
    return w == null
        ? ''
        : context.tr('until {date}', {'date': formatDayRange(w.end, w.end)});
  }

  Widget _festivalCard(BuildContext context, Occasion o, DateTime now) {
    final look = festiveLooks[o]!;
    final deals = dealCounts[o] ?? 0;
    // The day itself, or how far away it is.
    final day = sarawakHolidays
        .where(
          (h) =>
              h.occasion == o &&
              !h.span.end.isBefore(DateTime(now.year, now.month, now.day)),
        )
        .firstOrNull;
    final daysTo = day?.span.daysUntil(now);
    final when = day == null
        ? null
        : daysTo! <= 0
        ? context.tr('{name} is today!', {'name': context.tr(day.title)})
        : context.tr('{name} in {days} day(s)', {
            'name': context.tr(day.title),
            'days': daysTo,
          });
    return _Card(
      colors: look.colors,
      particles: look.particles,
      emoji: o.emoji,
      title: context.tr(look.greeting),
      lines: [
        ?when,
        if (deals > 0)
          '🏷️ ${context.tr('{count} {name} specials', {'count': deals, 'name': context.tr(o.label)})} · ${_until(context, o, now)}',
      ],
      action: deals > 0 ? context.tr('Specials') : context.tr('Calendar'),
      onTap: () =>
          context.push(deals > 0 ? '/products?occasion=${o.id}' : '/calendar'),
    );
  }

  Widget _examsCard(BuildContext context, DateTime now) {
    final deals = dealCounts[Occasion.exams] ?? 0;
    final exams = utsCalendar
        .where(
          (d) =>
              d.kind == CampusDateKind.exams &&
              !d.span.end.isBefore(DateTime(now.year, now.month, now.day)),
        )
        .firstOrNull;
    final daysTo = exams?.span.daysUntil(now) ?? 0;
    return _Card(
      colors: const [Color(0xFF283593), Color(0xFF4527A0)],
      emoji: Occasion.exams.emoji,
      title: context.tr('Exam season: you have got this!'),
      lines: [
        if (exams != null)
          daysTo > 0
              ? context.tr('Final exams start in {days} day(s)', {
                  'days': daysTo,
                })
              : context.tr('Final exams until {date}', {
                  'date': formatDayRange(exams.span.end, exams.span.end),
                }),
        if (deals > 0)
          '🏷️ ${context.tr('{count} exam specials (coffee, snacks)', {'count': deals})} · ${_until(context, Occasion.exams, now)}',
      ],
      action: deals > 0 ? context.tr('Specials') : context.tr('Calendar'),
      onTap: () => context.push(
        deals > 0 ? '/products?occasion=${Occasion.exams.id}' : '/calendar',
      ),
    );
  }

  /// Nothing on: the next festival or exams, as a slim line.
  Widget _comingUp(BuildContext context, DateTime now) {
    final next = [
      for (final o in Occasion.values)
        if (windowOf(o, now) case final w?) (o, w),
    ]..sort((a, b) => a.$2.start.compareTo(b.$2.start));
    if (next.isEmpty) return const SizedBox();
    final (o, w) = next.first;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Material(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/calendar'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Text(o.emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.tr('Next: {name} in {days} day(s)', {
                      'name': context.tr(o.label),
                      'days': w.daysUntil(now),
                    }),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  context.tr('Calendar'),
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Icon(Icons.chevron_right, color: theme.colorScheme.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.colors,
    required this.emoji,
    required this.title,
    required this.lines,
    required this.action,
    required this.onTap,
    this.particles,
  });

  final List<Color> colors;
  final String emoji;
  final String title;
  final List<String> lines;
  final String action;
  final VoidCallback onTap;
  final List<String>? particles;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const white = Colors.white;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Pressable(
        child: Semantics(
          button: true,
          label: [title, ...lines, action].join('. '),
          excludeSemantics: true,
          child: Material(
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: colors,
                ),
              ),
              child: InkWell(
                onTap: onTap,
                child: Stack(
                  children: [
                    if (particles case final p?)
                      Positioned.fill(
                        child: FestiveParticles(particles: p, count: 9),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: white.withValues(alpha: 0.18),
                            ),
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 24),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    color: white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                for (final line in lines)
                                  Text(
                                    line,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: white,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              action,
                              style: TextStyle(
                                color: colors.first,
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
