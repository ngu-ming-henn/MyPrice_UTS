import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../core/router.dart';
import '../core/theme.dart';
import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/product.dart';
import 'motion.dart';
import 'product_widgets.dart';

/// The categories as round pictures ("Best Categories": a real product
/// photo of each, or its emoji) and, below, the animated "Hot deal"
/// advert that cycles through real products.
class CategoriesAndDeal extends StatelessWidget {
  const CategoriesAndDeal({
    super.key,
    required this.featured,
    this.covers = const {},
  });

  final List<Product> featured;

  /// A product with a photo for each category's circle.
  final Map<String, Product> covers;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        children: [
          CategoryCircles(covers: covers),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: SizedBox(
              height: 150,
              child: HotDealCard(products: featured),
            ),
          ),
        ],
      ),
    );
  }
}

/// The five categories as round pictures in one row.
class CategoryCircles extends StatelessWidget {
  const CategoryCircles({super.key, this.covers = const {}});

  /// A product with a photo for each category's circle.
  final Map<String, Product> covers;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < productCategories.length; i++)
          Expanded(
            child: FadeSlideIn(
              delay: stagger(i, stepMs: 50),
              offset: 10,
              child: _CategoryCircle(
                category: productCategories[i],
                cover: covers[productCategories[i]],
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  const _CategoryCircle({required this.category, this.cover});
  final String category;
  final Product? cover;

  @override
  Widget build(BuildContext context) {
    final tint = categoryColor(category);
    final cover = this.cover;
    return Semantics(
      button: true,
      label: context.tr(category),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push(
          '/products?category=${Uri.encodeQueryComponent(category)}',
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.isDark
                      ? tint.withValues(alpha: 0.2)
                      : tint.withValues(alpha: 0.75),
                ),
                child: cover == null
                    ? Text(
                        categoryEmoji(category),
                        style: const TextStyle(fontSize: 26),
                      )
                    : ProductImage(product: cover, size: 46, radius: 8),
              ),
              const SizedBox(height: 6),
              Text(
                context.tr(category),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "HOT DEAL" advert: slides to the next real product every few seconds;
/// the product floats and the badge pulses. Tap to open the product.
/// [compact]: a portrait card for a narrow column (the photo above the
/// name and price).
class HotDealCard extends StatefulWidget {
  const HotDealCard({super.key, required this.products, this.compact = false});
  final List<Product> products;
  final bool compact;

  @override
  State<HotDealCard> createState() => _HotDealCardState();
}

class _HotDealCardState extends State<HotDealCard>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  Timer? _timer;
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 3200), (_) {
      if (mounted && widget.products.length > 1) {
        setState(() => _index = (_index + 1) % widget.products.length);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.products;
    final product = products.isEmpty
        ? null
        : products[_index % products.length];
    final onDeal = product?.isOnSaveFood ?? false;

    return Pressable(
      child: Material(
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: onDeal
                  ? const [Color(0xFFFF7A45), Color(0xFFE53935)]
                  : const [AppColors.primary, AppColors.primaryBright],
            ),
          ),
          child: InkWell(
            onTap: product == null
                ? () => context.push('/products')
                : () => openProduct(
                    context,
                    product,
                    heroTag: productHeroTag('top', product),
                  ),
            child: Stack(
              children: [
                // Soft circles for depth
                Positioned(
                  right: -30,
                  top: -30,
                  child: _Circle(size: 110, opacity: 0.12),
                ),
                Positioned(
                  left: -20,
                  bottom: -40,
                  child: _Circle(size: 90, opacity: 0.08),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          // A narrow card (small phone, longer Malay
                          // words): the badge shrinks, never overflows.
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: ScaleTransition(
                                  scale: Tween(begin: 0.94, end: 1.06).animate(
                                    CurvedAnimation(
                                      parent: _glow,
                                      curve: Curves.easeInOut,
                                    ),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      onDeal
                                          ? '🔥 ${context.tr('HOT DEAL')}'
                                          : '⭐ ${context.tr('TOP PICK')}',
                                      style: const TextStyle(
                                        color: AppColors.textOnAccent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (products.length > 1 && !widget.compact)
                            Row(
                              children: [
                                for (var i = 0; i < products.length; i++)
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    margin: const EdgeInsets.only(left: 3),
                                    width: i == _index % products.length
                                        ? 12
                                        : 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: i == _index % products.length
                                            ? 1
                                            : 0.45,
                                      ),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                              ],
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 500),
                          switchInCurve: Curves.easeOutCubic,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0.3, 0),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: product == null
                              ? _DealPlaceholder(key: const ValueKey('none'))
                              : _DealContent(
                                  key: ValueKey(product.barcode),
                                  product: product,
                                  compact: widget.compact,
                                ),
                        ),
                      ),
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

class _DealContent extends StatelessWidget {
  const _DealContent({super.key, required this.product, this.compact = false});
  final Product product;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    const white = Colors.white;
    final picture = Hero(
      tag: productHeroTag('top', product),
      transitionOnUserGestures: true,
      child: productPicture(product) != null
          ? ProductImage(product: product, size: compact ? 62 : 84, radius: 14)
          : Text(
              productEmoji(product),
              style: TextStyle(fontSize: compact ? 38 : 46),
            ),
    );
    if (compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(child: Floating(distance: 6, child: picture)),
          ),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: white,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 6,
            children: [
              Text(
                formatRM(product.effectivePriceSen),
                style: const TextStyle(
                  color: white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              if (product.isOnSaveFood)
                Text(
                  formatRM(product.priceSen),
                  style: TextStyle(
                    color: white.withValues(alpha: 0.8),
                    decoration: TextDecoration.lineThrough,
                    decorationColor: white,
                    fontSize: 11,
                  ),
                ),
            ],
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                formatRM(product.effectivePriceSen),
                style: const TextStyle(
                  color: white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              if (product.isOnSaveFood)
                Text(
                  formatRM(product.priceSen),
                  style: TextStyle(
                    color: white.withValues(alpha: 0.75),
                    decoration: TextDecoration.lineThrough,
                    decorationColor: white,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
        // The owner's photo (or the image link), floating gently.
        Floating(distance: 8, child: picture),
      ],
    );
  }
}

class _DealPlaceholder extends StatelessWidget {
  const _DealPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            context.tr('Pre-order now, skip the queue!'),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ),
        const Floating(
          distance: 8,
          child: Text('🛍️', style: TextStyle(fontSize: 44)),
        ),
      ],
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({required this.size, required this.opacity});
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
