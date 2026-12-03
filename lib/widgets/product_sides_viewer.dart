import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../models/product.dart';
import 'product_widgets.dart';

/// The name of a side, e.g. "Right side".
String productSideLabel(BuildContext context, String side) =>
    context.tr(switch (side) {
      'front' => 'Front',
      'right' => 'Right side',
      'back' => 'Back side',
      _ => 'Left side',
    });

/// Real photos of 2 to 4 sides (front, right, back, left): drag left or
/// right to turn the product. It turns by itself, slowly, until touched.
/// TalkBack users swipe up / down to change the side.
class ProductSidesViewer extends StatefulWidget {
  const ProductSidesViewer({
    super.key,
    required this.product,
    required this.sides,
    this.size = 180,
  });

  final Product product;

  /// (side, picture) in turning order.
  final List<(String, ProductPicture)> sides;
  final double size;

  @override
  State<ProductSidesViewer> createState() => _ProductSidesViewerState();
}

class _ProductSidesViewerState extends State<ProductSidesViewer> {
  int _index = 0;
  double _drag = 0;
  Timer? _auto;
  Timer? _resume;

  /// How far a finger moves to turn to the next side.
  static const _step = 56.0;

  int get _count => widget.sides.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ready every side now, so turning never flashes an empty tile.
    for (final (_, picture) in widget.sides) {
      precacheImage(picture.image, context);
    }
    // No turning by itself when the phone asks for less motion.
    if (MediaQuery.disableAnimationsOf(context)) {
      _stop();
    } else if (_auto == null && _resume == null) {
      _start();
    }
  }

  void _start() {
    _auto?.cancel();
    _auto = Timer.periodic(const Duration(milliseconds: 1800), (_) => _turn(1));
  }

  void _stop() {
    _auto?.cancel();
    _auto = null;
  }

  void _turn(int by) {
    if (!mounted || _count == 0) return;
    setState(() => _index = (_index + by) % _count);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _resume?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = widget.size;
    final index = _index.clamp(0, _count - 1);
    final (side, picture) = widget.sides[index];
    final label = productSideLabel(context, side);
    return Semantics(
      image: true,
      label: context.tr('{name}, photos of {count} sides', {
        'name': widget.product.name,
        'count': _count,
      }),
      value: label,
      // What TalkBack says after swiping up / down.
      increasedValue: productSideLabel(
        context,
        widget.sides[(index + 1) % _count].$1,
      ),
      decreasedValue: productSideLabel(
        context,
        widget.sides[(index - 1 + _count) % _count].$1,
      ),
      hint: context.tr('Drag to turn'),
      onIncrease: () => _turn(1),
      onDecrease: () => _turn(-1),
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _stop();
            _resume?.cancel();
          },
          onHorizontalDragUpdate: (d) {
            _drag += d.delta.dx;
            // Finger to the left: the product turns to show its right side.
            while (_drag <= -_step) {
              _drag += _step;
              _turn(1);
            }
            while (_drag >= _step) {
              _drag -= _step;
              _turn(-1);
            }
          },
          onHorizontalDragEnd: (_) {
            _drag = 0;
            _resume = Timer(const Duration(seconds: 3), () {
              _resume = null;
              if (mounted && !MediaQuery.disableAnimationsOf(context)) {
                _start();
              }
            });
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: size,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween(begin: 0.94, end: 1.0).animate(animation),
                      child: child,
                    ),
                  ),
                  child: ProductImage(
                    key: ValueKey(picture.key),
                    product: widget.product,
                    size: size,
                    radius: 24,
                    picture: picture,
                  ),
                ),
              ),
              // A soft shadow on the "table".
              Container(
                width: size * 0.6,
                height: 10,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size),
                  color: Colors.black.withValues(
                    alpha: context.isDark ? 0.45 : 0.12,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < _count; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == index ? 18 : 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: i == index
                            ? context.brand
                            : context.colors.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
