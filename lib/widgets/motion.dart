import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Small animations used around the app.

/// Delay for item [index] in a list, so items appear one after another
/// (capped, so long lists do not wait).
Duration stagger(int index, {int stepMs = 60}) =>
    Duration(milliseconds: stepMs * math.min(index, 8));

/// Fades and slides [child] up into place when it first appears.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 24,
  });

  final Widget child;
  final Duration delay;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _controller.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: AnimatedBuilder(
        animation: _curve,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, widget.offset * (1 - _curve.value)),
          child: child,
        ),
        child: widget.child,
      ),
    );
  }
}

/// Shrinks [child] a little while it is pressed. Taps still reach the
/// child's own InkWell / buttons.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = 0.96});
  final Widget child;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Counts up to [value] when it appears, and animates when it changes.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, this.style, this.format});
  final int value;
  final TextStyle? style;
  final String Function(int value)? format;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) {
        final shown = v.round();
        return Text(format?.call(shown) ?? '$shown', style: style);
      },
    );
  }
}

/// Floats [child] gently up and down (empty-state icons).
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.distance = 6});
  final Widget child;
  final double distance;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          widget.distance * Curves.easeInOut.transform(_controller.value) -
              widget.distance / 2,
        ),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Three dots that hop one after another: "sending", "verifying",
/// "placing your order".
class DotsLoader extends StatefulWidget {
  const DotsLoader({super.key, this.color, this.size = 9});
  final Color? color;
  final double size;

  @override
  State<DotsLoader> createState() => _DotsLoaderState();
}

class _DotsLoaderState extends State<DotsLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final size = widget.size;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Builder(
              builder: (context) {
                // Each dot hops a third of a beat after the one before.
                final t = (_controller.value - i * 0.18) % 1;
                final hop = t < 0.4 ? math.sin(math.pi * t / 0.4) : 0.0;
                return Padding(
                  padding: EdgeInsets.symmetric(horizontal: size * 0.28),
                  child: Transform.translate(
                    offset: Offset(0, -size * 0.9 * hop),
                    child: Opacity(
                      opacity: 0.55 + 0.45 * hop,
                      child: Container(
                        width: size,
                        height: size,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// A soft light sweeping across a rounded tile in [colour]: something is
/// loading here (a photo).
class Shimmer extends StatefulWidget {
  const Shimmer({
    super.key,
    required this.width,
    required this.height,
    this.radius = 12,
    required this.colour,
  });

  final double width;
  final double height;
  final double radius;
  final Color colour;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _sweep.stop();
    } else if (!_sweep.isAnimating) {
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = widget.colour.withValues(
      alpha: Theme.of(context).brightness == Brightness.dark ? 0.18 : 0.35,
    );
    final light = Colors.white.withValues(alpha: 0.45);
    return AnimatedBuilder(
      animation: _sweep,
      builder: (context, _) {
        final x = -1.5 + 3 * _sweep.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            gradient: LinearGradient(
              begin: Alignment(x - 0.6, -0.3),
              end: Alignment(x + 0.6, 0.3),
              colors: [base, Color.alphaBlend(light, base), base],
            ),
          ),
        );
      },
    );
  }
}

/// A title that flies to the next page under [tag] (e.g. a Home section's
/// name into the title of the list it opens) and back: on the way the old
/// words fade out as the new ones fade in. No [tag]: just the title.
class TitleHero extends StatelessWidget {
  const TitleHero({super.key, required this.tag, required this.child});

  final Object? tag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tag = this.tag;
    if (tag == null) return child;
    return Hero(
      tag: tag,
      transitionOnUserGestures: true,
      flightShuttleBuilder: (context, animation, direction, from, to) {
        // 0 -> 1 from the page being left to the page being opened.
        final t = direction == HeroFlightDirection.push
            ? animation
            : ReverseAnimation(animation);
        Widget words(BuildContext hero) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: (hero.widget as Hero).child,
        );
        return Material(
          type: MaterialType.transparency,
          child: Stack(
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: ReverseAnimation(t),
                  child: words(from),
                ),
              ),
              Positioned.fill(
                child: FadeTransition(opacity: t, child: words(to)),
              ),
            ],
          ),
        );
      },
      child: child,
    );
  }
}
