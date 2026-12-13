import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';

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

/// The glowing UTS-navy AI orb. It breathes slowly; while [listening] it
/// pulses with the loudness of the voice ([level], 0..1).
class AiOrb extends StatefulWidget {
  const AiOrb({
    super.key,
    this.size = 120,
    this.listening = false,
    this.level = 0,
    this.onTap,
    this.semanticLabel,
  });

  final double size;
  final bool listening;
  final double level;
  final VoidCallback? onTap;

  /// What TalkBack says, e.g. "Ask the AI". Null: decoration only.
  final String? semanticLabel;

  @override
  State<AiOrb> createState() => _AiOrbState();
}

class _AiOrbState extends State<AiOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    final orb = AnimatedBuilder(
      animation: _breath,
      builder: (context, _) {
        final breath = Curves.easeInOut.transform(_breath.value);
        final voice = widget.listening ? widget.level.clamp(0.0, 1.0) : 0.0;
        final glow = size * (0.10 + 0.06 * breath + 0.22 * voice);
        return SizedBox.square(
          dimension: size * 1.5,
          child: Center(
            child: Transform.scale(
              scale: 1 + 0.03 * breath + 0.08 * voice,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppColors.orbGradient,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBright.withValues(
                        alpha: widget.listening ? 0.55 : 0.35,
                      ),
                      blurRadius: glow * 1.6,
                      spreadRadius: glow * 0.35,
                    ),
                    BoxShadow(
                      color: AppColors.accent.withValues(alpha: 0.25),
                      blurRadius: glow * 2.4,
                      spreadRadius: glow * 0.1,
                    ),
                  ],
                ),
                // A soft highlight, like light on glass.
                child: Align(
                  alignment: const Alignment(-0.35, -0.45),
                  child: Container(
                    width: size * 0.32,
                    height: size * 0.2,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(size),
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    final label = widget.semanticLabel;
    if (label == null) return ExcludeSemantics(child: orb);
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: orb,
        ),
      ),
    );
  }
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

/// The SmartShop AI as a little robot: a navy head with a glowing visor,
/// cyan eyes that look around and blink, a smile, and an antenna light
/// that pulses. Still when the phone asks for less motion.
class AiMascot extends StatefulWidget {
  const AiMascot({super.key, this.size = 60});
  final double size;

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
          painter: _MascotPainter(_life.value),
        ),
      ),
    );
  }
}

class _MascotPainter extends CustomPainter {
  _MascotPainter(this.t);

  /// 0..1 through one 4.2 s loop.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    // A gentle bob.
    final bob = math.sin(t * 2 * math.pi) * s * 0.015;
    final c = Offset(s / 2, s * 0.57 + bob);
    final r = s * 0.37;

    // Antenna and its pulsing gold light.
    final pulse = 0.5 + 0.5 * math.sin(t * 4 * math.pi);
    final top = Offset(c.dx, c.dy - r - s * 0.1);
    canvas.drawLine(
      Offset(c.dx, c.dy - r + 2),
      top,
      Paint()
        ..color = const Color(0xFF9FB4FF)
        ..strokeWidth = s * 0.035
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      top,
      s * 0.09,
      Paint()
        ..color = AppColors.accent.withValues(alpha: 0.25 + 0.35 * pulse)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s * 0.04),
    );
    canvas.drawCircle(top, s * 0.045, Paint()..color = AppColors.accent);

    // Ears.
    final ear = Paint()..color = const Color(0xFF2A3DB8);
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

    // Eyes: look left and right now and then, and blink.
    final look = math.sin(t * 2 * math.pi) * r * 0.07;
    final blinkAt = (t - 0.9) / 0.06; // a quick blink near the loop's end
    final open = blinkAt > 0 && blinkAt < 1
        ? (1 - math.sin(blinkAt * math.pi)).clamp(0.08, 1.0)
        : 1.0;
    final eye = Paint()..color = const Color(0xFF7FF6FF);
    final glow = Paint()
      ..color = const Color(0xFF7FF6FF).withValues(alpha: 0.5)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08);
    for (final side in [-1.0, 1.0]) {
      final rect = Rect.fromCenter(
        center: Offset(c.dx + side * r * 0.3 + look, c.dy - r * 0.08),
        width: r * 0.2,
        height: r * 0.3 * open,
      );
      final rr = RRect.fromRectAndRadius(rect, Radius.circular(r * 0.1));
      canvas
        ..drawRRect(rr, glow)
        ..drawRRect(rr, eye);
    }

    // Smile.
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx + look * 0.5, c.dy + r * 0.12),
        width: r * 0.36,
        height: r * 0.22,
      ),
      0.15 * math.pi,
      0.7 * math.pi,
      false,
      Paint()
        ..color = const Color(0xFF7FF6FF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.07
        ..strokeCap = StrokeCap.round,
    );

    // Pink cheeks and a shine on the head.
    final cheek = Paint()
      ..color = const Color(0xFFFF8FB1).withValues(alpha: 0.55);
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
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.t != t;
}

/// The AI in the middle of the student's bottom bar: the robot in a white
/// ring that stands a little above the bar. Tap it and say what you want.
class AiNavButton extends StatelessWidget {
  const AiNavButton({super.key, required this.onTap, this.size = 60});
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return Semantics(
      button: true,
      label: context.tr('Ask the SmartShop AI by voice'),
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
              child: Center(child: AiMascot(size: size - 8)),
            ),
          ),
        ),
      ),
    );
  }
}
