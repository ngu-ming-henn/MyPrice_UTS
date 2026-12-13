import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import 'animated_tick.dart';
import 'motion.dart';

/// How a check ended: shown big for a moment before the overlay closes.
typedef VerifyOutcome = ({bool ok, String title, String? subtitle});

/// "Verifying…" over the blurred screen while [work] runs (a padlock and
/// hopping dots), then the lock turns into a tick that draws itself
/// ("Verified") or shakes into a red cross. Closes by itself and returns
/// what [work] returned; errors are passed on.
Future<T> showVerifying<T>(
  BuildContext context, {
  required Future<T> work,
  required String verifying,
  required VerifyOutcome Function(T result) outcome,
}) async {
  late T result;
  Object? error;
  final done = work.then<VerifyOutcome>(
    (r) {
      result = r;
      return outcome(r);
    },
    onError: (Object e) {
      error = e;
      return (
        ok: false,
        title: AppStrings.tr('Could not check it'),
        subtitle: AppStrings.tr('Please try again.'),
      );
    },
  );
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, _) =>
        _VerifyView(verifying: verifying, outcome: done),
  );
  if (error != null) throw error!;
  return result;
}

class _VerifyView extends StatefulWidget {
  const _VerifyView({required this.verifying, required this.outcome});
  final String verifying;
  final Future<VerifyOutcome> outcome;

  @override
  State<_VerifyView> createState() => _VerifyViewState();
}

class _VerifyViewState extends State<_VerifyView> {
  VerifyOutcome? _result;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    // Long enough to see the lock, even when the answer is instant.
    final results = await Future.wait([
      widget.outcome,
      Future<void>.delayed(const Duration(milliseconds: 900)),
    ]);
    if (!mounted) return;
    final result = results.first as VerifyOutcome;
    setState(() => _result = result);
    if (result.ok) {
      HapticFeedback.mediumImpact();
    } else {
      HapticFeedback.heavyImpact();
    }
    await Future<void>.delayed(Duration(milliseconds: result.ok ? 1300 : 1700));
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final result = _result;
    final Widget icon;
    if (result == null) {
      icon = Container(
        key: const ValueKey('lock'),
        width: 96,
        height: 96,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: AppColors.brandGradient,
        ),
        child: const Icon(Icons.lock_rounded, color: Colors.white, size: 44),
      );
    } else if (result.ok) {
      icon = const AnimatedTick(key: ValueKey('ok'), size: 96);
    } else {
      icon = _Shake(
        key: const ValueKey('no'),
        child: Container(
          width: 96,
          height: 96,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.error,
          ),
          child: const Icon(Icons.close_rounded, color: Colors.white, size: 52),
        ),
      );
    }
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: ColoredBox(
        color: theme.colorScheme.surface.withValues(alpha: 0.55),
        child: Center(
          child: Semantics(
            liveRegion: true,
            label: result?.title ?? context.tr('Verifying…'),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: CurvedAnimation(
                      parent: animation,
                      curve: Curves.easeOutBack,
                    ),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: icon,
                ),
                const SizedBox(height: 22),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Column(
                    key: ValueKey(result?.title),
                    children: [
                      Text(
                        result?.title ?? context.tr('Verifying…'),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          result == null
                              ? widget.verifying
                              : result.subtitle ?? '',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 20,
                  child: result == null
                      ? DotsLoader(color: theme.colorScheme.primary)
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shakes [child] side to side once ("wrong code").
class _Shake extends StatelessWidget {
  const _Shake({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(math.sin(t * math.pi * 6) * 12 * (1 - t), 0),
        child: child,
      ),
      child: child,
    );
  }
}
