import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import 'festive.dart';

/// The soft pearl background of the student Home and the AI assistant.
class PearlBackground extends StatelessWidget {
  const PearlBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: context.isDark
          ? AppColors.pearlGradientDark
          : AppColors.pearlGradient,
    ),
    child: child,
  );
}

/// Bars that move with the voice while the assistant listens.
class SoundWave extends StatelessWidget {
  const SoundWave({super.key, required this.level, this.bars = 18});
  final double level;
  final int bars;

  @override
  Widget build(BuildContext context) {
    final color = context.brand;
    return ExcludeSemantics(
      child: SizedBox(
        height: 24,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < bars; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                width: 3,
                height:
                    4 +
                    20 *
                        level.clamp(0.0, 1.0) *
                        (0.35 + 0.65 * math.sin(i * 0.9).abs()),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// What the robot is doing; its face and antenna follow.
enum MascotMood { idle, listening, thinking, happy }

/// A festive hat or decoration for the robot (see festive themes).
enum MascotHat { santa, cny, songkok, gawai, deepavali, merdeka }

/// The SmartShop AI as a little robot: a navy head with a glowing visor,
/// cyan eyes that look around and blink, a smile, and an antenna light
/// that pulses. Its [mood] changes the face: listening opens the mouth
/// with the voice ([level]), thinking looks up with "...", happy smiles
/// with ^ ^ eyes. [lookAt] (-1..1 each way) points the eyes; [wave] and
/// [hop] (0..1) play a hello. Still when the phone asks for less motion.
class AiMascot extends StatefulWidget {
  const AiMascot({
    super.key,
    this.size = 60,
    this.mood = MascotMood.idle,
    this.level = 0,
    this.lookAt,
    this.wave = 0,
    this.hop = 0,
    this.hat,
    this.ground = false,
  });

  final double size;
  final MascotMood mood;
  final double level;
  final Offset? lookAt;
  final double wave;
  final double hop;
  final MascotHat? hat;

  /// A soft shadow under it (when it stands on the page).
  final bool ground;

  @override
  State<AiMascot> createState() => _AiMascotState();
}

class _AiMascotState extends State<AiMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _life = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _life.stop();
      _life.value = 0.3;
    } else if (!_life.isAnimating) {
      _life.repeat();
    }
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _life,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _MascotPainter(
            t: _life.value,
            mood: widget.mood,
            level: widget.level.clamp(0.0, 1.0),
            lookAt: widget.lookAt,
            wave: widget.wave,
            hop: widget.hop,
            hat: widget.hat,
            ground: widget.ground,
          ),
        ),
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter({
    required this.t,
    required this.mood,
    required this.level,
    required this.lookAt,
    required this.wave,
    required this.hop,
    required this.hat,
    required this.ground,
  });

  /// 0..1 through one 4.2 s loop.
  final double t;
  final MascotMood mood;
  final double level;
  final Offset? lookAt;
  final double wave;
  final double hop;
  final MascotHat? hat;
  final bool ground;

  static const _cyan = Color(0xFF7FF6FF);
  static const _armColour = Color(0xFF2A3DB8);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final loop = t * 2 * math.pi;
    // A gentle bob, a little hop for hello.
    final bob = math.sin(loop) * s * 0.015;
    final lift = hop * s * 0.1;
    final hatted = hat != null;
    final r = s * (hatted ? 0.33 : 0.37);
    final c = Offset(s / 2, s * (hatted ? 0.6 : 0.57) + bob - lift);

    if (ground) {
      // The shadow shrinks while it hops.
      final shrink = 1 - hop * 0.35;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(s / 2, s * 0.985),
          width: r * 1.5 * shrink,
          height: s * 0.04 * shrink,
        ),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.14 * shrink)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.02),
      );
    }

    // Antenna and its light: gold, pink while listening (with the voice),
    // cyan blinking while thinking. A hat covers it (the flag uses it).
    if (hat == null || hat == MascotHat.merdeka || hat == MascotHat.deepavali) {
      final listening = mood == MascotMood.listening;
      final thinking = mood == MascotMood.thinking;
      final pulse = listening
          ? 0.4 + 0.6 * level
          : thinking
          ? (math.sin(loop * 6) > 0 ? 1.0 : 0.3)
          : 0.5 + 0.5 * math.sin(loop * 2);
      final light = listening
          ? const Color(0xFFFF5C8A)
          : thinking
          ? _cyan
          : AppColors.accent;
      final top = Offset(c.dx, c.dy - r - s * 0.1);
      canvas.drawLine(
        Offset(c.dx, c.dy - r + 2),
        top,
        Paint()
          ..color = const Color(0xFF9FB4FF)
          ..strokeWidth = s * 0.035
          ..strokeCap = StrokeCap.round,
      );
      if (hat == MascotHat.merdeka) {
        _flag(canvas, top, s);
      } else {
        canvas.drawCircle(
          top,
          s * (0.09 + 0.03 * pulse),
          Paint()
            ..color = light.withValues(alpha: 0.25 + 0.4 * pulse)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
        );
        canvas.drawCircle(top, s * 0.045, Paint()..color = light);
      }
    }

    // Ears (they glow while listening).
    final ear = Paint()
      ..color = mood == MascotMood.listening
          ? Color.lerp(_armColour, _cyan, 0.35 + 0.4 * level)!
          : _armColour;
    for (final side in [-1.0, 1.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(c.dx + side * r * 1.02, c.dy + r * 0.05),
            width: r * 0.2,
            height: r * 0.5,
          ),
          Radius.circular(r * 0.1),
        ),
        ear,
      );
    }

    // Hello: the right arm waves.
    if (wave > 0 && wave < 1) {
      final show = math.sin(wave * math.pi).clamp(0.0, 1.0);
      final shoulder = Offset(c.dx + r * 1.02, c.dy + r * 0.25);
      final angle = -math.pi / 2.6 + math.sin(wave * math.pi * 6) * 0.45;
      final hand =
          shoulder +
          Offset(math.cos(angle), math.sin(angle)) * (r * 0.75 * show);
      canvas.drawLine(
        shoulder,
        hand,
        Paint()
          ..color = _armColour
          ..strokeWidth = r * 0.16
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        hand,
        r * 0.16 * show,
        Paint()..color = const Color(0xFF6E8BFF),
      );
    }

    // Head: a round navy-to-blue ball.
    final head = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.45),
          colors: [Color(0xFF6E8BFF), Color(0xFF2F4BD6), Color(0xFF1A1A6E)],
          stops: [0, 0.55, 1],
        ).createShader(head),
    );

    // Visor.
    final visor = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(c.dx, c.dy - r * 0.02),
        width: r * 1.36,
        height: r * 0.8,
      ),
      Radius.circular(r * 0.36),
    );
    canvas.drawRRect(
      visor,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B1033), Color(0xFF151C52)],
        ).createShader(visor.outerRect),
    );

    // Where the eyes look: the finger, else up while thinking, else they
    // wander now and then.
    final Offset look;
    if (lookAt case final at?) {
      look = Offset(
        at.dx.clamp(-1.0, 1.0) * r * 0.14,
        at.dy.clamp(-1.0, 1.0) * r * 0.08,
      );
    } else if (mood == MascotMood.thinking) {
      look = Offset(r * 0.1 * math.sin(loop * 2), -r * 0.08);
    } else if (mood == MascotMood.listening) {
      look = Offset.zero;
    } else {
      look = Offset(math.sin(loop) * r * 0.07, 0);
    }
    final blinkAt = (t - 0.9) / 0.06; // a quick blink near the loop's end
    final open = blinkAt > 0 && blinkAt < 1
        ? (1 - math.sin(blinkAt * math.pi)).clamp(0.08, 1.0)
        : 1.0;
    final eye = Paint()..color = _cyan;
    final glow = Paint()
      ..color = _cyan.withValues(alpha: 0.5)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08);
    for (final side in [-1.0, 1.0]) {
      final at = Offset(
        c.dx + side * r * 0.3 + look.dx,
        c.dy - r * 0.08 + look.dy,
      );
      if (mood == MascotMood.happy) {
        // ^ ^
        final arc = Rect.fromCenter(
          center: at,
          width: r * 0.26,
          height: r * 0.24,
        );
        final stroke = Paint()
          ..color = _cyan
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.08
          ..strokeCap = StrokeCap.round;
        canvas
          ..drawArc(arc, math.pi * 1.1, math.pi * 0.8, false, glow)
          ..drawArc(arc, math.pi * 1.1, math.pi * 0.8, false, stroke);
        continue;
      }
      final tall = mood == MascotMood.listening ? 0.36 : 0.3;
      final rect = Rect.fromCenter(
        center: at,
        width: r * 0.2,
        height: r * tall * open,
      );
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(r * 0.1));
      canvas
        ..drawRRect(rr, glow)
        ..drawRRect(rr, eye);
    }

    // Mouth.
    final mouthAt = Offset(c.dx + look.dx * 0.5, c.dy + r * 0.14);
    final line = Paint()
      ..color = _cyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.07
      ..strokeCap = StrokeCap.round;
    switch (mood) {
      case MascotMood.listening:
        // Opens with the voice.
        canvas.drawOval(
          Rect.fromCenter(
            center: mouthAt,
            width: r * 0.26,
            height: r * (0.06 + 0.2 * level),
          ),
          Paint()..color = _cyan,
        );
      case MascotMood.thinking:
        canvas.drawLine(
          mouthAt + Offset(-r * 0.1, r * 0.02),
          mouthAt + Offset(r * 0.08, 0),
          line,
        );
      case MascotMood.happy:
        canvas.drawArc(
          Rect.fromCenter(
            center: mouthAt.translate(0, -r * 0.04),
            width: r * 0.46,
            height: r * 0.34,
          ),
          0.1 * math.pi,
          0.8 * math.pi,
          false,
          line,
        );
      case MascotMood.idle:
        canvas.drawArc(
          Rect.fromCenter(
            center: mouthAt.translate(0, -r * 0.02),
            width: r * 0.36,
            height: r * 0.22,
          ),
          0.15 * math.pi,
          0.7 * math.pi,
          false,
          line,
        );
    }

    // Pink cheeks (brighter when happy) and a shine on the head.
    final cheek = Paint()
      ..color = const Color(0xFFFF8FB1)
          .withValues(alpha: mood == MascotMood.happy ? 0.8 : 0.55);
    for (final side in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(c.dx + side * r * 0.58, c.dy + r * 0.48),
          width: r * 0.22,
          height: r * 0.12,
        ),
        cheek,
      );
    }
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx - r * 0.42, c.dy - r * 0.62),
        width: r * 0.42,
        height: r * 0.2,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.35),
    );

    // Thinking: "..." rising beside the head.
    if (mood == MascotMood.thinking) {
      for (var i = 0; i < 3; i++) {
        final phase = ((t * 3 - i * 0.25) % 1 + 1) % 1;
        canvas.drawCircle(
          Offset(c.dx + r * (0.95 + 0.22 * i), c.dy - r * (0.75 + 0.18 * i)),
          r * (0.06 + 0.02 * i),
          Paint()..color = _cyan.withValues(alpha: 0.3 + 0.7 * phase),
        );
      }
    }

    if (hat case final hat?) _hat(canvas, hat, c, r, s);
  }

  /// A festive hat on top of the head.
  void _hat(Canvas canvas, MascotHat hat, Offset c, double r, double s) {
    // White parts get a soft grey edge, so they show on a white page.
    final edge = Paint()
      ..color = const Color(0xFF9E9E9E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.035;
    switch (hat) {
      case MascotHat.santa:
        final cone = Path()
          ..moveTo(c.dx - r * 0.78, c.dy - r * 0.6)
          ..quadraticBezierTo(
            c.dx - r * 0.1,
            c.dy - r * 1.75,
            c.dx + r * 0.95,
            c.dy - r * 1.42,
          )
          ..quadraticBezierTo(
            c.dx + r * 0.5,
            c.dy - r * 1.1,
            c.dx + r * 0.8,
            c.dy - r * 0.58,
          )
          ..close();
        canvas.drawPath(
          cone,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFE53935), Color(0xFFB71C1C)],
            ).createShader(cone.getBounds()),
        );
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r * 0.92),
          math.pi * 1.08,
          math.pi * 0.84,
          false,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.24
            ..strokeCap = StrokeCap.round,
        );
        final pompom = Offset(c.dx + r * 0.95, c.dy - r * 1.42);
        canvas
          ..drawCircle(pompom, r * 0.17, Paint()..color = Colors.white)
          ..drawCircle(pompom, r * 0.17, edge);
      case MascotHat.cny:
        // A red cap with a gold rim and knot.
        final cap = Path()
          ..addArc(
            Rect.fromCircle(center: c, radius: r * 1.03),
            math.pi * 1.05,
            math.pi * 0.9,
          )
          ..close();
        canvas.drawPath(cap, Paint()..color = const Color(0xFFD32F2F));
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r * 0.9),
          math.pi * 1.1,
          math.pi * 0.8,
          false,
          Paint()
            ..color = const Color(0xFFFFC107)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.1,
        );
        canvas.drawCircle(
          Offset(c.dx, c.dy - r * 1.05),
          r * 0.14,
          Paint()..color = const Color(0xFFFFC107),
        );
      case MascotHat.songkok:
        final top = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(c.dx, c.dy - r * 0.95),
            width: r * 1.25,
            height: r * 0.5,
          ),
          Radius.circular(r * 0.14),
        );
        canvas.drawRRect(top, Paint()..color = const Color(0xFF1C1B2E));
        canvas.drawLine(
          Offset(c.dx - r * 0.5, c.dy - r * 1.12),
          Offset(c.dx + r * 0.1, c.dy - r * 1.12),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.18)
            ..strokeWidth = r * 0.06
            ..strokeCap = StrokeCap.round,
        );
      case MascotHat.gawai:
        // Hornbill feathers on a beaded band.
        for (final (angle, tall) in [(-0.35, 1.0), (0.0, 1.2), (0.35, 1.0)]) {
          canvas.save();
          canvas.translate(c.dx + angle * r * 0.9, c.dy - r * 0.8);
          canvas.rotate(angle * 0.9);
          final feather = Rect.fromCenter(
            center: Offset(0, -r * 0.45 * tall),
            width: r * 0.22,
            height: r * 0.9 * tall,
          );
          canvas
            ..drawOval(feather, Paint()..color = const Color(0xFFFFFBF0))
            ..drawOval(feather, edge);
          canvas.drawOval(
            Rect.fromLTWH(
              feather.left,
              feather.top,
              feather.width,
              feather.height * 0.32,
            ),
            Paint()..color = const Color(0xFF212121),
          );
          canvas.restore();
        }
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: r * 0.9),
          math.pi * 1.12,
          math.pi * 0.76,
          false,
          Paint()
            ..color = const Color(0xFFEF6C00)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.2,
        );
        for (var i = 0; i < 7; i++) {
          final a = math.pi * (1.17 + i * 0.11);
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * (r * 0.9),
            r * 0.045,
            Paint()..color = i.isEven ? Colors.black : Colors.white,
          );
        }
      case MascotHat.deepavali:
        // A marigold garland under the face.
        for (var i = 0; i < 9; i++) {
          final a = math.pi * (0.12 + i * 0.095);
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * (r * 0.98),
            r * 0.12,
            Paint()
              ..color = i.isEven
                  ? const Color(0xFFFF9800)
                  : const Color(0xFFFFD54F),
          );
        }
      case MascotHat.merdeka:
        break; // the flag is on the antenna
    }
  }

  /// A small Jalur Gemilang on the antenna.
  void _flag(Canvas canvas, Offset top, double s) {
    final w = s * 0.24;
    final h = s * 0.15;
    final at = Offset(top.dx, top.dy - h * 0.1);
    final wobble = math.sin(t * 2 * math.pi * 2) * s * 0.008;
    for (var i = 0; i < 6; i++) {
      canvas.drawRect(
        Rect.fromLTWH(at.dx, at.dy + i * h / 6 + wobble, w, h / 6),
        Paint()..color = i.isEven ? const Color(0xFFCC0001) : Colors.white,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(at.dx, at.dy + wobble, w * 0.5, h * 0.55),
      Paint()..color = const Color(0xFF010066),
    );
    canvas.drawCircle(
      Offset(at.dx + w * 0.25, at.dy + h * 0.27 + wobble),
      h * 0.15,
      Paint()..color = const Color(0xFFFFCC00),
    );
  }

  @override
  bool shouldRepaint(_MascotPainter old) =>
      old.t != t ||
      old.mood != mood ||
      old.level != level ||
      old.lookAt != lookAt ||
      old.wave != wave ||
      old.hop != hop ||
      old.hat != hat;
}

/// The robot on the AI page, alive: it stands on a soft shadow, waves and
/// hops when tapped ([onTap]), and its eyes follow a finger dragged on it.
class RobotBuddy extends StatefulWidget {
  const RobotBuddy({
    super.key,
    this.size = 150,
    this.mood = MascotMood.idle,
    this.level = 0,
    this.hat,
    this.onTap,
    this.semanticLabel,
  });

  final double size;
  final MascotMood mood;
  final double level;
  final MascotHat? hat;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<RobotBuddy> createState() => RobotBuddyState();
}

class RobotBuddyState extends State<RobotBuddy>
    with SingleTickerProviderStateMixin {
  late final AnimationController _hello = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Offset? _look;

  /// Waves and hops (also on its own when the page opens).
  void hello() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _hello.forward(from: 0);
  }

  @override
  void dispose() {
    _hello.dispose();
    super.dispose();
  }

  void _lookTowards(Offset local) {
    final half = widget.size / 2;
    setState(
      () => _look = Offset((local.dx - half) / half, (local.dy - half) / half),
    );
  }

  @override
  Widget build(BuildContext context) {
    final robot = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _lookTowards(d.localPosition),
      onTapUp: (_) => setState(() => _look = null),
      onTap: () {
        hello();
        widget.onTap?.call();
      },
      onPanUpdate: (d) => _lookTowards(d.localPosition),
      onPanEnd: (_) => setState(() => _look = null),
      child: AnimatedBuilder(
        animation: _hello,
        builder: (context, _) {
          final v = _hello.value;
          return AiMascot(
            size: widget.size,
            mood: widget.mood,
            level: widget.level,
            lookAt: _look,
            wave: v,
            hop: math.sin(math.min(1, v * 2.5) * math.pi) * (v < 0.4 ? 1 : 0),
            hat: widget.hat,
            ground: true,
          );
        },
      ),
    );
    final label = widget.semanticLabel;
    if (label == null) return ExcludeSemantics(child: robot);
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(child: robot),
    );
  }
}

/// What the robot says, in a speech bubble with a tail pointing down at it.
/// A new [text] pops in.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fill = context.isDark ? AppColors.surfaceDark : Colors.white;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.8, end: 1.0).animate(animation),
          alignment: Alignment.bottomCenter,
          child: child,
        ),
      ),
      child: Column(
        key: ValueKey(text),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 300),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          CustomPaint(size: const Size(18, 9), painter: _TailPainter(fill)),
        ],
      ),
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.colour);
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = colour,
  );

  @override
  bool shouldRepaint(_TailPainter old) => old.colour != colour;
}

/// Three dots bouncing one after another: the AI is writing.
class TypingDots extends StatefulWidget {
  const TypingDots({super.key});

  @override
  State<TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colour = context.brand;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _beat,
        builder: (context, _) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Transform.translate(
                offset: Offset(
                  0,
                  -5 *
                      math
                          .sin(((_beat.value - i * 0.18) % 1) * math.pi)
                          .clamp(0.0, 1.0),
                ),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: colour.withValues(alpha: 0.4 + 0.2 * i),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The AI in the middle of the student's bottom bar: the robot in a white
/// ring that stands a little above the bar. Tap it to chat (type first; the
/// mic is there too).
class AiNavButton extends StatelessWidget {
  const AiNavButton({super.key, required this.onTap, this.size = 60});
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Semantics(
      button: true,
      label: context.tr('Ask the SmartShop AI'),
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: dark ? AppColors.surfaceDark : Colors.white,
          border: Border.all(
            color: dark ? AppColors.surfaceDark : Colors.white,
            width: 3,
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: dark ? 0.5 : 0.22),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Ink(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.primaryBright.withValues(alpha: 0.14),
                    AppColors.accent.withValues(alpha: 0.18),
                  ],
                ),
              ),
              child: Center(
                child: AiMascot(size: size - 8, hat: festiveHat(context)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
