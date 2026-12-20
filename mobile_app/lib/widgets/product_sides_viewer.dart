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

/// The owner's photos of 2 to 4 sides (front, right, back, left), like a
/// shop's photo gallery: swipe left or right; the dots show which side.
/// TalkBack users swipe up / down to change the side.
class ProductSidesViewer extends StatefulWidget {
  const ProductSidesViewer({
    super.key,
    required this.product,
    required this.sides,
    this.size = 220,
  });

  final Product product;

  /// (side, picture) in order.
  final List<(String, ProductPicture)> sides;
  final double size;

  @override
  State<ProductSidesViewer> createState() => _ProductSidesViewerState();
}

class _ProductSidesViewerState extends State<ProductSidesViewer> {
  final _pages = PageController();
  int _index = 0;

  int get _count => widget.sides.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ready every side now, so swiping never shows an empty tile.
    for (final (_, picture) in widget.sides) {
      precacheImage(picture.image, context);
    }
  }

  void _show(int index) => _pages.animateToPage(
    index % _count,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = widget.size;
    final index = _index.clamp(0, _count - 1);
    final label = productSideLabel(context, widget.sides[index].$1);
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
      hint: context.tr('Swipe to see each side'),
      onIncrease: () => _show(index + 1),
      onDecrease: () => _show(index - 1 + _count),
      child: ExcludeSemantics(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: size,
              child: PageView.builder(
                controller: _pages,
                itemCount: _count,
                onPageChanged: (i) => setState(() => _index = i),
                itemBuilder: (context, i) => Center(
                  child: ProductImage(
                    key: ValueKey(widget.sides[i].$2.key),
                    product: widget.product,
                    size: size,
                    radius: 24,
                    picture: widget.sides[i].$2,
                  ),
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
    );
  }
}
