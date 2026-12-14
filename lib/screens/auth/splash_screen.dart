import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/router.dart';
import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../widgets/brand.dart';
import '../../widgets/motion.dart';
import 'welcome_screen.dart';

/// Opening animation (about 2.6 s): the logo pops in and its tick draws,
/// SMARTSHOP settles letter by letter, then the UTS line. At the end only
/// the logo stays, right where the login screen picks it up. The router
/// leaves once [gate] is finished and the login state is known; until then
/// three dots hop under the logo.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.gate});
  final SplashGate gate;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );

  Animation<double> _part(
    double begin,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: curve),
  );

  late final _logoIn = _part(0, 0.22, Curves.easeOutBack);
  late final _tick = _part(0.14, 0.38);
  late final _spark = _part(0.32, 0.52, Curves.elasticOut);
  late final _word = _part(0.26, 0.56);
  late final _tagline = _part(0.42, 0.66);
  late final _footer = _part(0.5, 0.74);
  late final _leave = _part(0.84, 1, Curves.easeIn);

  AuthViewModel? _auth;

  @override
  void initState() {
    super.initState();
    if (widget.gate.done) {
      // Seen already (e.g. loading the profile after login): no replay.
      _intro.value = 1;
    } else {
      _intro.addStatusListener((status) {
        if (status == AnimationStatus.completed) widget.gate.finish();
      });
      _intro.addListener(_hurry);
      _intro.forward();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The welcome's products, ready before it starts.
    WelcomeScreen.precache(context);
    _auth ??= context.read<AuthViewModel>()..addListener(_hurry);
  }

  /// Already signed in: the welcome comes next with its own show, so the
  /// opening ends once the logo and its tick are in (about 1 s).
  void _hurry() {
    if (_auth?.status == AuthStatus.signedIn && _intro.value >= 0.4) {
      widget.gate.finish();
    }
  }

  @override
  void dispose() {
    _auth?.removeListener(_hurry);
    _intro.dispose();
    super.dispose();
  }

  Widget _fadeUp(double t, Widget child, {double leave = 0}) => Opacity(
    opacity: (t * (1 - leave)).clamp(0, 1),
    child: Transform.translate(offset: Offset(0, 14 * (1 - t)), child: child),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.openingGradient),
          child: AnimatedBuilder(
            animation: _intro,
            builder: (context, _) {
              final leave = _leave.value;
              return Stack(
                children: [
                  Center(
                    child: Opacity(
                      opacity: _logoIn.value.clamp(0, 1),
                      child: Transform.scale(
                        scale: 0.5 + 0.5 * _logoIn.value,
                        child: SmartShopLogo(
                          size: 96,
                          tick: _tick.value,
                          spark: _spark.value,
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: const Alignment(0, 0.32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _fadeUp(
                          _word.value,
                          leave: leave,
                          Text(
                            'SMARTSHOP',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              // The letters close in as the word appears.
                              letterSpacing: 6 + 10 * (1 - _word.value),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _fadeUp(
                          _tagline.value,
                          leave: leave,
                          Text(
                            context.tr('Pre-order  ·  QR pickup  ·  Go green'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                        const SizedBox(height: 28),
                        // Still loading after the intro: hop.
                        AnimatedOpacity(
                          opacity: _intro.isCompleted ? 1 : 0,
                          duration: const Duration(milliseconds: 300),
                          child: _intro.isCompleted
                              ? Semantics(
                                  label: context.tr('Please wait'),
                                  child: const DotsLoader(color: Colors.white),
                                )
                              : const SizedBox(height: 18),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 36 + MediaQuery.paddingOf(context).bottom,
                    child: _fadeUp(
                      _footer.value,
                      leave: leave,
                      Column(
                        children: [
                          const UtsCrest(size: 40),
                          const SizedBox(height: 8),
                          Text(
                            context.tr('University of Technology Sarawak'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            context.tr('UTS Koperasi'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
