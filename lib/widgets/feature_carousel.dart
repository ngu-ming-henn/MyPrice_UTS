import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/strings.dart';

/// One slide: a related photo, a colour fading over it (so the white text
/// is easy to read), what it is, and where a tap goes.
class FeatureSlide {
  const FeatureSlide({
    required this.image,
    required this.tint,
    required this.leading,
    required this.title,
    required this.body,
    required this.credit,
    required this.onTap,
  });

  /// e.g. 'assets/images/slide_meal.jpg'.
  final String image;

  /// Solid on the left (behind the text), see-through on the right.
  final Color tint;
  final Widget leading;
  final String title;
  final String body;

  /// The photographer and licence (free photos need it).
  final String credit;
  final VoidCallback onTap;
}

/// Several features in one rectangle: swipe left / right, or wait, it
/// moves on every few seconds (not when the phone asks for less motion).
/// The photo zooms in very slowly. The dots below show where you are and
/// can be tapped.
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

  /// A narrow column (beside the hot deal): the text across the bottom,
  /// the photo above it.
  final bool compact;
  final EdgeInsets pagePadding;

  @override
  State<FeatureCarousel> createState() => _FeatureCarouselState();
}

class _FeatureCarouselState extends State<FeatureCarousel>
    with SingleTickerProviderStateMixin {
  final _pages = PageController();
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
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
      _zoom.stop();
    } else {
      _zoom.repeat(reverse: true);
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
    _zoom.dispose();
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
                  zoom: _zoom,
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
                              ? slides[i].tint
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
  const _Slide({required this.slide, required this.zoom, this.compact = false});

  final FeatureSlide slide;
  final Animation<double> zoom;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const light = Colors.white;
    return Semantics(
      button: true,
      label: '${slide.title}. ${slide.body}',
      excludeSemantics: true,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: slide.onTap,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The photo, zooming in and out very slowly.
              AnimatedBuilder(
                animation: zoom,
                builder: (context, child) => Transform.scale(
                  scale: 1 + 0.08 * Curves.easeInOut.transform(zoom.value),
                  alignment: Alignment.centerRight,
                  child: child,
                ),
                child: Image(
                  image: AssetImage(slide.image),
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  // Compact: clear at the top, solid behind the text at the
                  // bottom. Wide: solid on the left, clear on the right.
                  gradient: compact
                      ? LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            slide.tint.withValues(alpha: 0.15),
                            slide.tint.withValues(alpha: 0.85),
                            slide.tint.withValues(alpha: 0.97),
                          ],
                          stops: const [0, 0.5, 1],
                        )
                      : LinearGradient(
                          colors: [
                            slide.tint.withValues(alpha: 0.96),
                            slide.tint.withValues(alpha: 0.88),
                            slide.tint.withValues(alpha: 0.0),
                          ],
                          stops: const [0, 0.5, 0.85],
                        ),
                ),
              ),
              Padding(
                padding: compact
                    ? const EdgeInsets.fromLTRB(12, 10, 12, 6)
                    : const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    slide.leading,
                    const Spacer(),
                    FractionallySizedBox(
                      widthFactor: compact ? 1 : 0.62,
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slide.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                (compact
                                        ? theme.textTheme.titleSmall
                                        : theme.textTheme.titleMedium)
                                    ?.copyWith(
                                      color: light,
                                      fontWeight: FontWeight.w700,
                                    ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            slide.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: light,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      slide.credit,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: light,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
