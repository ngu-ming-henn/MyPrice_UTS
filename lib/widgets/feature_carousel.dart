import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import 'cutout_image.dart';

/// One slide: a colour gradient, a picture of real shop items standing on
/// it (cut-out photos, like the hot deal card beside it), what it is, and
/// where a tap goes. All slides share this look.
class FeatureSlide {
  const FeatureSlide({
    required this.colors,
    required this.art,
    required this.leading,
    required this.title,
    required this.body,
    required this.onTap,
  });

  /// The card's gradient, top left to bottom right (white text on it).
  final List<Color> colors;

  /// The picture, e.g. [SlideCutout]s; scaled to fit its place.
  final Widget art;
  final Widget leading;
  final String title;
  final String body;
  final VoidCallback onTap;
}

/// A product photo that ships with the app, cut out, for a slide's
/// picture; tilted by [turn] (in turns, e.g. -0.02).
class SlideCutout extends StatelessWidget {
  const SlideCutout(this.slug, {super.key, this.size = 100, this.turn = 0});

  /// e.g. "nasi_lemak_bungkus" (assets/sample_photos).
  final String slug;
  final double size;
  final double turn;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: turn * 2 * math.pi,
    child: Image(
      image: AssetCutoutImage(slug),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => SizedBox.square(dimension: size),
    ),
  );
}

/// Several features in one rectangle: swipe left / right, or wait, it
/// moves on every few seconds (not when the phone asks for less motion).
/// The picture floats gently. The dots below show where you are and can
/// be tapped.
class FeatureCarousel extends StatefulWidget {
  const FeatureCarousel({
    super.key,
    required this.slides,
    this.height = 172,
    this.compact = false,
    this.pagePadding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<FeatureSlide> slides;
  final double height;

  /// A narrow column (beside the hot deal): the picture above, the text
  /// across the bottom.
  final bool compact;
  final EdgeInsets pagePadding;

  @override
  State<FeatureCarousel> createState() => _FeatureCarouselState();
}

class _FeatureCarouselState extends State<FeatureCarousel>
    with SingleTickerProviderStateMixin {
  final _pages = PageController();
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  Timer? _auto;
  int _page = 0;
  bool _calm = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _calm = MediaQuery.disableAnimationsOf(context);
    if (_calm) {
      _auto?.cancel();
      _auto = null;
      _float.stop();
    } else {
      _float.repeat(reverse: true);
      _restartTimer();
    }
  }

  void _restartTimer() {
    _auto?.cancel();
    if (_calm || widget.slides.length < 2) return;
    _auto = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pages.hasClients) return;
      _pages.animateToPage(
        (_page + 1) % widget.slides.length,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  void _goTo(int page) {
    _pages.animateToPage(
      page,
      duration: Duration(milliseconds: _calm ? 1 : 450),
      curve: Curves.easeOutCubic,
    );
    _restartTimer();
  }

  @override
  void dispose() {
    _auto?.cancel();
    _float.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final slides = widget.slides;
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: NotificationListener<ScrollStartNotification>(
            // A finger on it: wait again before moving on by itself.
            onNotification: (n) {
              if (n.dragDetails != null) _restartTimer();
              return false;
            },
            child: PageView.builder(
              controller: _pages,
              itemCount: slides.length,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, i) => Padding(
                padding: widget.pagePadding,
                child: _Slide(
                  slide: slides[i],
                  float: _float,
                  compact: widget.compact,
                ),
              ),
            ),
          ),
        ),
        // The toggles: 48 px tall each, so they are easy to tap.
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < slides.length; i++)
              Semantics(
                button: true,
                selected: i == _page,
                label: context.tr('Slide {n} of {count}: {title}', {
                  'n': i + 1,
                  'count': slides.length,
                  'title': slides[i].title,
                }),
                excludeSemantics: true,
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => _goTo(i),
                  child: SizedBox(
                    width: 40,
                    height: 48,
                    child: Center(
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: i == _page ? 22 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _page
                              ? slides[i].colors.first
                              : Theme.of(context).colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({
    required this.slide,
    required this.float,
    this.compact = false,
  });

  final FeatureSlide slide;
  final Animation<double> float;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const light = Colors.white;
    final title = Text(
      slide.title,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style:
          (compact ? theme.textTheme.titleSmall : theme.textTheme.titleMedium)
              ?.copyWith(
                color: light,
                fontWeight: FontWeight.w700,
                height: 1.2,
              ),
    );
    final body = Text(
      slide.body,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: light.withValues(alpha: 0.92),
        height: 1.25,
      ),
    );
    // The picture floats up and down a little, on a soft shadow.
    final art = AnimatedBuilder(
      animation: float,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, -4 * Curves.easeInOut.transform(float.value)),
        child: child,
      ),
      child: FittedBox(child: slide.art),
    );
    final picture = Stack(
      alignment: Alignment.bottomCenter,
      children: [
        FractionallySizedBox(
          widthFactor: 0.6,
          child: SizedBox(
            height: 12,
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 3),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  shape: const OvalBorder(),
                  color: Colors.black.withValues(alpha: 0.28),
                ),
              ),
            ),
          ),
        ),
        Padding(padding: const EdgeInsets.only(bottom: 4), child: art),
      ],
    );

    return Semantics(
      button: true,
      label: '${slide.title}. ${slide.body}',
      excludeSemantics: true,
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: slide.colors,
            ),
          ),
          child: InkWell(
            onTap: slide.onTap,
            child: Stack(
              children: [
                // Soft circles for depth, as on the hot deal card.
                const Positioned(right: -34, top: -34, child: _Glow(120, 0.14)),
                const Positioned(
                  left: -24,
                  bottom: -44,
                  child: _Glow(100, 0.08),
                ),
                Padding(
                  padding: compact
                      ? const EdgeInsets.fromLTRB(12, 10, 12, 12)
                      : const EdgeInsets.fromLTRB(16, 14, 12, 14),
                  child: compact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // As wide as the card (not just the badge).
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: Stack(
                                  children: [
                                    Positioned.fill(left: 34, child: picture),
                                    slide.leading,
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            title,
                            const SizedBox(height: 2),
                            body,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  slide.leading,
                                  const Spacer(),
                                  title,
                                  const SizedBox(height: 2),
                                  body,
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(flex: 2, child: picture),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow(this.size, this.opacity);
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
    ),
  );
}
