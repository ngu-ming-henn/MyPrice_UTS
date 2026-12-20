import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/app_user.dart';
import '../../models/campus_calendar.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/student/home_view_model.dart' show DayPart, dayPartOf;
import '../../widgets/brand.dart';
import '../../widgets/cutout_image.dart';

/// Lays the welcome over the app while [WelcomeGate.showing]. The page under
/// it (Home, or the staff dashboard) is already open and loading, and shows
/// as the welcome lifts away.
class WelcomeLayer extends StatelessWidget {
  const WelcomeLayer({super.key, required this.gate, required this.child});
  final WelcomeGate gate;
  final Widget child;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: gate,
    builder: (context, page) {
      final on = gate.showing;
      return Stack(
        fit: StackFit.expand,
        children: [
          // TalkBack reads the welcome only, not the page under it.
          ExcludeSemantics(excluding: on, child: page!),
          if (on) WelcomeScreen(gate: gate),
        ],
      );
    },
    child: child,
  );
}

/// 👋 The welcome (5 s; tap anywhere or Skip to go on): after logging in or
/// signing up, and each time the app opens already signed in. Koperasi
/// products drop into the SmartShop bag, the name springs in over a gold
/// brush stroke, then the shop's hours and the wallet and green points; the
/// bag's "ready" tick draws and the navy lifts away like a curtain (the
/// login header's curve), showing Home under it ([WelcomeGate]).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.gate});
  final WelcomeGate gate;

  /// The products that drop in: the app's own cut-out photos.
  static const items = [
    'chocolate_muffin.thumb',
    'dutch_lady_strawberry_milk_200ml.thumb',
    '100plus_isotonic_500ml.thumb',
    'curry_puff.thumb',
    'black_ballpoint_pens_3_pcs.thumb',
    'chocolate_bar.thumb',
    'coca_cola_can_320ml.thumb',
  ];

  /// Gets the photos ready early (the opening screen calls it), so nothing
  /// pops in halfway down.
  static void precache(BuildContext context) {
    for (final slug in items) {
      precacheImage(AssetCutoutImage(slug), context).ignore();
    }
  }

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  /// The animation plays in the first 3 s; the finished welcome then stays
  /// until 5 s, so there is time to read it.
  static const _playMs = 3000;
  static const _showMs = 5000;

  /// The whole show (the Skip ring); Home opens when it ends.
  late final _show = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _showMs),
  );

  /// How far the animation is (0..1): done after [_playMs].
  double get _played => (_show.value * _showMs / _playMs).clamp(0.0, 1.0);

  /// The curtain lifting away at the end.
  late final _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  /// The soft light behind drifts all the time.
  late final _drift = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  bool _started = false;
  bool _leaving = false;
  Timer? _still;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    WelcomeScreen.precache(context);
    if (MediaQuery.disableAnimationsOf(context)) {
      // Less motion: everything at once, with a moment to read it.
      _show.value = 1;
      _still = Timer(const Duration(milliseconds: _showMs), _leave);
    } else {
      _show.addStatusListener((s) {
        if (s == AnimationStatus.completed) _leave();
      });
      _show.forward();
      _drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _still?.cancel();
    _show.dispose();
    _out.dispose();
    _drift.dispose();
    super.dispose();
  }

  /// On to Home (at the end, or tapped / Skip): the curtain lifts.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    _still?.cancel();
    _show.stop();
    if (!MediaQuery.disableAnimationsOf(context)) await _out.forward();
    if (mounted) widget.gate.finish();
  }

  /// [t] (0..1 of the show) as 0..1 between [begin] and [end].
  static double _part(double t, double begin, double end, [Curve? curve]) {
    final x = ((t - begin) / (end - begin)).clamp(0.0, 1.0);
    return (curve ?? Curves.easeOutCubic).transform(x);
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    final size = MediaQuery.sizeOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: AnimatedBuilder(
        animation: Listenable.merge([_show, _out, _drift]),
        builder: (context, _) {
          final lift = Curves.easeInOutCubic.transform(_out.value);
          return ClipPath(
            clipper: _LiftClipper(lift),
            // Only clipped while it lifts.
            clipBehavior: lift == 0 ? Clip.none : Clip.antiAlias,
            child: Scaffold(
              body: Semantics(
                label: context.tr('Tap anywhere to continue'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _leave,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      gradient: AppColors.openingGradient,
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ..._backdrop(size),
                        // The words and the bag rise with the curtain.
                        Opacity(
                          opacity: (1 - 1.6 * lift).clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, -size.height * 0.3 * lift),
                            child: _scene(context, size, user),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Two soft lights that drift slowly (blue up top, gold lower down).
  List<Widget> _backdrop(Size size) {
    final d = Curves.easeInOut.transform(_drift.value);
    Widget glow(Color colour, double diameter) => Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(colors: [colour, colour.withValues(alpha: 0)]),
      ),
    );
    return [
      Positioned(
        left: -size.width * 0.35 + 40 * d,
        top: size.height * 0.04 + 24 * d,
        child: glow(
          AppColors.primaryBright.withValues(alpha: 0.45),
          size.width * 1.1,
        ),
      ),
      Positioned(
        right: -size.width * 0.4 + 36 * d,
        top: size.height * 0.5 - 30 * d,
        child: glow(AppColors.accent.withValues(alpha: 0.13), size.width),
      ),
    ];
  }

  Widget _scene(BuildContext context, Size size, AppUser? user) {
    final theme = Theme.of(context);
    final t = _played;
    final pad = MediaQuery.paddingOf(context);

    // The bag, a little above the middle (the words fill the space below).
    final bagW = math.min(size.width * 0.5, 220.0);
    final bag = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.37),
      width: bagW,
      height: bagW * 0.82,
    );
    final bagIn = _part(t, 0, 0.14, Curves.easeOutBack);

    // The products, one after another.
    const starts = [0.05, 0.12, 0.18, 0.25, 0.31, 0.38, 0.44];
    const fromX = [0.16, 0.82, 0.34, 0.68, 0.22, 0.76, 0.5];
    const intoX = [-0.2, 0.18, -0.06, 0.22, -0.14, 0.1, 0.0];
    const spin = [-0.7, 0.6, -0.4, 0.8, -0.5, 0.5, -0.3];
    const fall = 0.28;
    const item = 80.0;
    final drops = <Widget>[];
    var bump = 0.0;
    for (var i = 0; i < WelcomeScreen.items.length; i++) {
      final p = ((t - starts[i]) / fall).clamp(0.0, 1.0);
      if (p <= 0 || p >= 1) continue;
      final rim = bag.top - item * 0.35;
      final x0 = size.width * fromX[i];
      final x1 = bag.center.dx + bagW * intoX[i];
      double x, y, turn, scale = 1;
      if (p < 0.62) {
        // Falling faster and faster, drifting over the bag.
        final q = p / 0.62;
        x = x0 + (x1 - x0) * Curves.easeOut.transform(q);
        y = -item * (1.5 + i % 3) + (rim + item * (1.5 + i % 3)) * q * q;
        turn = spin[i] * (1 - 0.8 * q);
      } else if (p < 0.8) {
        // A little bounce on the rim...
        final b = (p - 0.62) / 0.18;
        x = x1;
        y = rim - 24 * math.sin(math.pi * b);
        turn = spin[i] * 0.2 * (1 - b);
      } else {
        // ...then into the bag (it goes behind the front).
        final s = (p - 0.8) / 0.2;
        x = x1;
        y = rim + item * 0.95 * Curves.easeIn.transform(s);
        turn = 0;
        scale = 1 - 0.15 * s;
      }
      // The bag gives a little as each one lands.
      final hit = ((p - 0.62) / 0.12).clamp(0.0, 1.0);
      if (hit > 0 && hit < 1) bump = math.max(bump, math.sin(math.pi * hit));
      drops.add(
        Positioned(
          left: x - item / 2,
          top: y - item / 2,
          child: Transform.rotate(
            angle: turn,
            child: Transform.scale(
              scale: scale,
              child: SizedBox.square(
                dimension: item,
                child: Image(
                  image: AssetCutoutImage(WelcomeScreen.items[i]),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  excludeFromSemantics: true,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final tick = _part(t, 0.68, 0.82);
    final spark = _part(t, 0.76, 0.92, Curves.elasticOut);
    final pulse = _part(t, 0.8, 1, Curves.easeOut);
    Widget bagLayer({required bool front}) => Positioned.fromRect(
      rect: bag.inflate(bagW * 0.5),
      child: Opacity(
        opacity: bagIn.clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.6 + 0.4 * bagIn,
          child: CustomPaint(
            painter: _BagPainter(
              front: front,
              margin: bagW * 0.5,
              squash: bump,
              tick: tick,
              spark: spark,
              pulse: pulse,
            ),
          ),
        ),
      ),
    );

    // The words under the bag.
    final newHere =
        user?.createdAt != null &&
        DateTime.now().difference(user!.createdAt!) <
            const Duration(minutes: 30);
    final name = (user?.name ?? '').trim().split(RegExp(r'\s+')).first;
    final hello = _part(t, 0.16, 0.36);
    final nameIn = _part(t, 0.24, 0.5, Curves.easeOutBack);
    final brush = _part(t, 0.42, 0.62, Curves.easeInOut);
    final line = _part(t, 0.5, 0.66);
    final pillsIn = [_part(t, 0.58, 0.76), _part(t, 0.64, 0.82)];
    final hint = _part(t, 0.72, 0.9);
    const white = Colors.white;

    Widget fadeUp(double v, Widget child) => Opacity(
      opacity: v.clamp(0.0, 1.0),
      child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child),
    );

    Widget pill(double v, String emoji, String text) => Opacity(
      opacity: v.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: 0.7 + 0.3 * Curves.easeOutBack.transform(v),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: white.withValues(alpha: 0.2)),
          ),
          child: Text(
            '$emoji  $text',
            style: theme.textTheme.labelLarge?.copyWith(
              color: white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );

    final pills = user == null
        ? const <(String, String)>[]
        : user.isStaff
        ? [('🧾', context.tr(user.isOwner ? 'Owner' : 'Crew'))]
        : [
            ('👛', formatRM(user.walletSen)),
            (
              '🌱',
              context.tr('{points} green points', {'points': user.greenPoints}),
            ),
          ];

    return Stack(
      children: [
        bagLayer(front: false),
        ...drops,
        bagLayer(front: true),
        Positioned(
          left: 24,
          right: 24,
          top: bag.bottom + 30,
          child: Column(
            children: [
              fadeUp(
                hello,
                Text(
                  context.tr(
                    newHere ? 'Welcome to SmartShop,' : 'Welcome back,',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: white.withValues(alpha: 0.85),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Opacity(
                opacity: _part(t, 0.24, 0.34).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.6 + 0.4 * nameIn,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CustomPaint(
                      // A gold brush stroke under the name.
                      painter: _BrushPainter(brush),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          name.isEmpty ? 'SmartShop' : name,
                          style: theme.textTheme.displayMedium?.copyWith(
                            color: white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              fadeUp(
                line,
                Text(
                  _hours(context, user),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: white.withValues(alpha: 0.8),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (i, (emoji, text)) in pills.indexed)
                    pill(pillsIn[i.clamp(0, 1)], emoji, text),
                ],
              ),
            ],
          ),
        ),
        // Skip, with the seconds left as a ring.
        Positioned(
          top: pad.top + 8,
          right: 12,
          child: Opacity(
            opacity: _part(t, 0.05, 0.2).clamp(0.0, 1.0),
            child: Material(
              color: white.withValues(alpha: 0.14),
              shape: StadiumBorder(
                side: BorderSide(color: white.withValues(alpha: 0.22)),
              ),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _leave,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          context.tr('Skip'),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(
                            // The whole 5 s, not just the animation.
                            value: _show.value,
                            strokeWidth: 2.2,
                            color: white,
                            backgroundColor: white.withValues(alpha: 0.25),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // At the bottom: the hint, then the UTS Koperasi (as on the
        // opening screen).
        Positioned(
          left: 0,
          right: 0,
          bottom: pad.bottom + 24,
          child: Column(
            children: [
              Opacity(
                opacity: hint.clamp(0.0, 1.0),
                child: Text(
                  context.tr('Tap anywhere to continue'),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: white.withValues(alpha: 0.6),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Opacity(
                opacity: _part(t, 0.1, 0.3).clamp(0.0, 1.0),
                child: Column(
                  children: [
                    const UtsCrest(size: 34),
                    const SizedBox(height: 6),
                    Text(
                      context.tr('UTS Koperasi'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: white.withValues(alpha: 0.75),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Good morning ☀️" and the koperasi's hours today.
  String _hours(BuildContext context, AppUser? user) {
    final now = DateTime.now();
    String time(int hour) => formatTime(DateTime(2000, 1, 1, hour));
    final greeting = context.tr(switch (dayPartOf(now)) {
      DayPart.morning => 'Good morning ☀️',
      DayPart.afternoon => 'Good afternoon 🌤️',
      DayPart.evening => 'Good evening 🌙',
    });
    final holiday = holidayOn(now);
    final shop = holiday != null
        ? context.tr('UTS Koperasi · closed today ({day})', {
            'day': context.tr(holiday.title),
          })
        : ShopLocation.isOpen(now)
        ? context.tr('UTS Koperasi · open until {time}', {
            'time': time(AppRules.closingHour),
          })
        : context.tr('UTS Koperasi · opens {time}', {
            'time': time(AppRules.openingHour),
          });
    return '$greeting\n$shop';
  }
}

/// The welcome's bottom edge as it lifts: the login header's curve (see
/// CurtainClipper), from below the screen ([lift] 0) to above it (1).
class _LiftClipper extends CustomClipper<Path> {
  _LiftClipper(this.lift);
  final double lift;

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = (size.height + 140) * (1 - lift) - 140 * lift;
    return Path()
      ..lineTo(0, h - 20)
      ..cubicTo(w * 0.34, h + 22, w * 0.74, h - 16, w, h - 100)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(_LiftClipper oldClipper) => oldClipper.lift != lift;
}

/// The SmartShop bag (the logo's bag, big): [front] is the body (drawn over
/// the products so they drop inside), else the handle behind them. It
/// gives a little ([squash]) as a product lands; [tick] draws the "ready"
/// tick, [spark] pops the gold spark and [pulse] sends a ring of light out.
class _BagPainter extends CustomPainter {
  _BagPainter({
    required this.front,
    required this.margin,
    required this.squash,
    required this.tick,
    required this.spark,
    required this.pulse,
  });

  final bool front;

  /// Room around the bag (for the handle, the spark and the squash).
  final double margin;
  final double squash;
  final double tick;
  final double spark;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final body = Rect.fromLTRB(
      margin,
      margin,
      size.width - margin,
      size.height - margin,
    );
    if (!front && pulse > 0 && pulse < 1) {
      canvas.drawCircle(
        body.center,
        body.width * (0.62 + 0.45 * pulse),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35 * (1 - pulse))
          ..style = PaintingStyle.stroke
          ..strokeWidth = body.width * 0.03,
      );
    }
    // Squashed from the bottom middle.
    canvas.translate(body.center.dx, body.bottom);
    canvas.scale(1 + 0.05 * squash, 1 - 0.06 * squash);
    canvas.translate(-body.center.dx, -body.bottom);

    final w = body.width;
    final h = body.height;
    if (!front) {
      final handle = Path()
        ..moveTo(body.left + w * 0.3, body.top + h * 0.16)
        ..lineTo(body.left + w * 0.3, body.top - h * 0.02)
        ..arcToPoint(
          Offset(body.right - w * 0.3, body.top - h * 0.02),
          radius: Radius.circular(w * 0.2),
        )
        ..lineTo(body.right - w * 0.3, body.top + h * 0.16);
      canvas.drawPath(
        handle,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.075
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    // A soft shadow under the bag.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(body.center.dx, body.bottom + h * 0.1),
        width: w * 0.9,
        height: h * 0.12,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    final r = w * 0.09;
    final inset = w * 0.06;
    final shape = Path()
      ..moveTo(body.left + inset + r, body.top)
      ..lineTo(body.right - inset - r, body.top)
      ..quadraticBezierTo(
        body.right - inset,
        body.top,
        body.right - inset + w * 0.008,
        body.top + r,
      )
      ..lineTo(body.right - w * 0.005, body.bottom - r)
      ..quadraticBezierTo(body.right, body.bottom, body.right - r, body.bottom)
      ..lineTo(body.left + r, body.bottom)
      ..quadraticBezierTo(
        body.left,
        body.bottom,
        body.left + w * 0.005,
        body.bottom - r,
      )
      ..lineTo(body.left + inset - w * 0.008, body.top + r)
      ..quadraticBezierTo(
        body.left + inset,
        body.top,
        body.left + inset + r,
        body.top,
      )
      ..close();
    canvas.drawPath(shape, Paint()..color = Colors.white);
    // The handle's two rivets.
    final rivet = Paint()..color = AppColors.primary;
    canvas.drawCircle(
      Offset(body.left + w * 0.3, body.top + h * 0.16),
      w * 0.035,
      rivet,
    );
    canvas.drawCircle(
      Offset(body.right - w * 0.3, body.top + h * 0.16),
      w * 0.035,
      rivet,
    );

    if (tick > 0) {
      final path = Path()
        ..moveTo(body.left + w * 0.3, body.top + h * 0.58)
        ..lineTo(body.left + w * 0.44, body.top + h * 0.74)
        ..lineTo(body.left + w * 0.72, body.top + h * 0.4);
      final paint = Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.1
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final m in path.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * tick), paint);
      }
    }

    if (spark > 0) {
      canvas.save();
      canvas.translate(body.right + w * 0.02, body.top - h * 0.2);
      canvas.scale(spark * w / 40);
      final star = Path()
        ..moveTo(0, -5)
        ..quadraticBezierTo(0.8, -0.8, 5, 0)
        ..quadraticBezierTo(0.8, 0.8, 0, 5)
        ..quadraticBezierTo(-0.8, 0.8, -5, 0)
        ..quadraticBezierTo(-0.8, -0.8, 0, -5)
        ..close();
      canvas.drawPath(star, Paint()..color = AppColors.accent);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BagPainter old) =>
      old.front != front ||
      old.margin != margin ||
      old.squash != squash ||
      old.tick != tick ||
      old.spark != spark ||
      old.pulse != pulse;
}

/// A gold brush stroke drawn left to right under the text ([progress]).
class _BrushPainter extends CustomPainter {
  _BrushPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final y = size.height * 0.86;
    final path = Path()
      ..moveTo(size.width * 0.02, y)
      ..cubicTo(
        size.width * 0.3,
        y - size.height * 0.1,
        size.width * 0.65,
        y + size.height * 0.06,
        size.width * 0.98,
        y - size.height * 0.08,
      );
    // A wide soft stroke and a narrow bright one: like a brush.
    for (final (width, alpha) in [(0.26, 0.4), (0.12, 0.95)]) {
      final paint = Paint()
        ..color = AppColors.accent.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.height * width
        ..strokeCap = StrokeCap.round;
      for (final m in path.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * progress), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_BrushPainter old) => old.progress != progress;
}
