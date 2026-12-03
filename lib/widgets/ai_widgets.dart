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

/// "Tap the AI and say what you want…": the pill at the bottom of Home
/// that opens the voice assistant.
class AiBar extends StatelessWidget {
  const AiBar({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: context.tr('Ask the SmartShop AI by voice'),
      excludeSemantics: true,
      child: Material(
        color: theme.colorScheme.surface,
        elevation: 6,
        shadowColor: AppColors.primaryBright.withValues(alpha: 0.35),
        shape: StadiumBorder(
          side: BorderSide(
            color: AppColors.primaryBright.withValues(alpha: 0.35),
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox.square(
                  dimension: 40,
                  child: FittedBox(child: AiOrb(size: 40)),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    context.tr('Tap the AI and say what you want…'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(Icons.mic_none_rounded, color: context.brand),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
