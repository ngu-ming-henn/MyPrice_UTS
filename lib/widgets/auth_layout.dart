import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import 'brand.dart';

/// Layout for the screens before login: a navy header with a sweeping
/// curve (SMARTSHOP and the UTS crest) and the form on the page below.
///
/// With [reveal] (the login screen) the page opens all navy, like the end
/// of the opening animation, then the navy draws back into the curved
/// header while the form rises into view.
class AuthScaffold extends StatefulWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.showBack = false,
    this.headerIcon,
    this.footer,
    this.reveal = false,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final bool showBack;

  /// Replaces the SmartShop wordmark in the header.
  final Widget? headerIcon;

  /// Shown under the form, e.g. "New student? Create an account".
  final Widget? footer;

  final bool reveal;

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
    value: widget.reveal ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (!widget.reveal) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _reveal.value = 1;
      } else {
        _reveal.forward();
      }
    });
  }

  @override
  void dispose() {
    _reveal.dispose();
    super.dispose();
  }

  static double _part(double t, double begin, double end, Curve curve) =>
      curve.transform(Interval(begin, end).transform(t));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context).height;

    final form = Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.child,
          if (widget.footer != null) ...[
            const SizedBox(height: 12),
            widget.footer!,
          ],
          const SizedBox(height: 16),
          Text(
            context.tr('University of Technology Sarawak · UTS Koperasi'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: AnimatedBuilder(
          animation: _reveal,
          child: form,
          builder: (context, form) {
            final t = _reveal.value;
            final shrink = _part(t, 0.12, 0.82, Curves.easeInOutCubic);
            final textIn = _part(t, 0.45, 1, Curves.easeOutCubic);
            final formIn = _part(t, 0.5, 1, Curves.easeOutCubic);
            final logoOut = 1 - _part(t, 0, 0.3, Curves.easeIn);
            return Stack(
              children: [
                SingleChildScrollView(
                  physics: t < 1 ? const NeverScrollableScrollPhysics() : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(
                        minHeight: (screen + 140) * (1 - shrink),
                        contentOpacity: textIn,
                        title: widget.title,
                        subtitle: widget.subtitle,
                        showBack: widget.showBack,
                        icon: widget.headerIcon,
                      ),
                      Opacity(
                        opacity: formIn,
                        child: Transform.translate(
                          offset: Offset(0, 40 * (1 - formIn)),
                          child: form,
                        ),
                      ),
                    ],
                  ),
                ),
                // The logo from the opening screen, fading as the page opens.
                if (logoOut > 0)
                  IgnorePointer(
                    child: Center(
                      child: Opacity(
                        opacity: logoOut,
                        child: Transform.scale(
                          scale: 1 - 0.15 * (1 - logoOut),
                          child: const SmartShopLogo(size: 96),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.minHeight,
    required this.contentOpacity,
    required this.title,
    required this.subtitle,
    required this.showBack,
    required this.icon,
  });

  final double minHeight;
  final double contentOpacity;
  final String title;
  final String subtitle;
  final bool showBack;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final top = MediaQuery.paddingOf(context).top;
    return ClipPath(
      clipper: _SweepCurve(),
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        decoration: const BoxDecoration(gradient: AppColors.openingGradient),
        padding: EdgeInsets.fromLTRB(24, top + 8, 24, 112),
        child: Opacity(
          opacity: contentOpacity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (showBack)
                    const BackButton(color: Colors.white)
                  else
                    const SizedBox(height: 48),
                  const Spacer(),
                  const _UtsBadge(),
                ],
              ),
              const SizedBox(height: 20),
              icon ??
                  Row(
                    children: [
                      const SmartShopLogo(size: 40, shadow: false),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Text(
                          'SMARTSHOP',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 5,
                          ),
                        ),
                      ),
                    ],
                  ),
              const SizedBox(height: 22),
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.82),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// UTS crest + name, top right of the header.
class _UtsBadge extends StatelessWidget {
  const _UtsBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          UtsCrest(size: 30),
          SizedBox(width: 8),
          Text(
            'UTS',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

/// The header's bottom edge: low on the left, sweeping up to the right.
class _SweepCurve extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 20)
      ..cubicTo(w * 0.34, h + 22, w * 0.74, h - 16, w, h - 100)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(_SweepCurve oldClipper) => false;
}
