import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/utils/format.dart';

/// Small icons that come alive now and then (every few seconds, briefly),
/// for the shortcuts on Home. Still when the phone asks for less motion.
abstract class _LiveIcon extends StatefulWidget {
  const _LiveIcon({super.key, required this.size, required this.colour});
  final double size;
  final Color colour;

  Widget paint(BuildContext context, double t);

  @override
  State<_LiveIcon> createState() => _LiveIconState();
}

class _LiveIconState extends State<_LiveIcon>
    with SingleTickerProviderStateMixin {
  // One move in the first part of each loop, then a pause.
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
      _loop.value = 1;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _loop,
        // 0..1 during the move (the first 30% of the loop), then 1.
        builder: (context, _) =>
            widget.paint(context, (_loop.value / 0.3).clamp(0.0, 1.0)),
      ),
    ),
  );
}

/// A desk calendar showing today's month and day; its page turns now and
/// then.
class LiveCalendarIcon extends _LiveIcon {
  const LiveCalendarIcon({super.key, super.size = 30, required super.colour});

  @override
  Widget paint(BuildContext context, double t) {
    final now = DateTime.now();
    final s = size;
    // The page lifts away and the next one drops in.
    final angle = t < 0.5 ? -t * math.pi : (1 - t) * math.pi;
    final page = Container(
      width: s * 0.82,
      height: s * 0.86,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(s * 0.16),
        border: Border.all(color: colour.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            height: s * 0.28,
            width: double.infinity,
            color: const Color(0xFFE53935),
            alignment: Alignment.center,
            child: Text(
              dateFormat('MMM').format(now).toUpperCase(),
              style: TextStyle(
                color: Colors.white,
                fontSize: s * 0.17,
                fontWeight: FontWeight.w800,
                height: 1,
              ),
            ),
          ),
          Expanded(
            child: Center(
              child: Text(
                '${now.day}',
                style: TextStyle(
                  color: const Color(0xFF212121),
                  fontSize: s * 0.36,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    return Center(
      child: Transform(
        alignment: Alignment.topCenter,
        transform: Matrix4.identity()
          ..setEntry(3, 2, 0.004)
          ..rotateX(angle),
        child: page,
      ),
    );
  }
}

/// A wallet with a coin dropping in now and then.
class LiveWalletIcon extends _LiveIcon {
  const LiveWalletIcon({super.key, super.size = 30, required super.colour});

  @override
  Widget paint(BuildContext context, double t) {
    final s = size;
    // The coin falls in the first 70%, the wallet bumps as it lands.
    final fall = (t / 0.7).clamp(0.0, 1.0);
    final bump = t > 0.7 ? math.sin((t - 0.7) / 0.3 * math.pi) : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        if (t > 0 && t < 0.75)
          Positioned(
            top: -s * 0.35 + fall * s * 0.45,
            child: Opacity(
              opacity: (1 - fall * 0.6).clamp(0.0, 1.0),
              child: Container(
                width: s * 0.3,
                height: s * 0.3,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFFFC83D),
                  border: Border.all(color: const Color(0xFFB8860B)),
                ),
              ),
            ),
          ),
        Transform.scale(
          scale: 1 + 0.12 * bump,
          child: Icon(
            Icons.account_balance_wallet_rounded,
            size: s * 0.8,
            color: colour,
          ),
        ),
      ],
    );
  }
}

/// A map pin that hops now and then, above its shadow.
class LivePinIcon extends _LiveIcon {
  const LivePinIcon({super.key, super.size = 30, required super.colour});

  @override
  Widget paint(BuildContext context, double t) {
    final s = size;
    // Two hops, the second smaller.
    final hop = t < 0.5
        ? math.sin(t / 0.5 * math.pi)
        : 0.45 * math.sin((t - 0.5) / 0.5 * math.pi);
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          bottom: s * 0.04,
          child: Container(
            width: s * 0.36 * (1 - 0.35 * hop),
            height: s * 0.09,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.16 * (1 - 0.5 * hop)),
              borderRadius: BorderRadius.circular(s),
            ),
          ),
        ),
        Transform.translate(
          offset: Offset(0, -s * 0.1 - hop * s * 0.22),
          child: Icon(Icons.location_on_rounded, size: s * 0.78, color: colour),
        ),
      ],
    );
  }
}
