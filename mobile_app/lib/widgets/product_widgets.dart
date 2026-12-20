import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../core/utils/format.dart';
import '../l10n/strings.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../viewmodels/cart_view_model.dart';
import 'cart_fly.dart';
import 'common.dart';
import 'cutout_image.dart';
import 'motion.dart';

/// A product picture to show and its cache name.
typedef ProductPicture = ({ImageProvider image, String key});

/// The owner's own photo (small, background removed), else the image
/// link; null: the emoji tile.
ProductPicture? productPicture(Product p) {
  if (p.thumb case final thumb?) {
    final key = '${p.barcode}/thumb/${p.photoVersion}';
    return (image: CutoutImage(thumb, cacheKey: key), key: key);
  }
  if (p.imageUrl case final url?) {
    return (image: CachedNetworkImageProvider(url), key: url);
  }
  return null;
}

IconData categoryIcon(String category) => switch (category) {
  'Food' => Icons.rice_bowl,
  'Drinks' => Icons.local_drink,
  'Snacks' => Icons.cookie,
  'Stationery' => Icons.edit_note,
  _ => Icons.shopping_basket,
};

String categoryEmoji(String category) => switch (category) {
  'Food' => '🍱',
  'Drinks' => '🥤',
  'Snacks' => '🍿',
  'Stationery' => '✏️',
  _ => '🛍️',
};

/// Soft background colour for each category's picture.
Color categoryColor(String category) => switch (category) {
  'Food' => const Color(0xFFFFE0B2),
  'Drinks' => const Color(0xFFB3E5FC),
  'Snacks' => const Color(0xFFFFCDD2),
  'Stationery' => const Color(0xFFD1C4E9),
  _ => const Color(0xFFC8E6C9),
};

/// Products without a photo get an emoji that matches the name (first
/// match wins), or the category.
const _emojiByKeyword = <String, String>{
  'candle': '🕯️',
  'bread': '🍞',
  'roti': '🍞',
  'bun': '🥯',
  'muffin': '🧁',
  'puff': '🥟',
  'sandwich': '🥪',
  'nasi': '🍛',
  'noodle': '🍜',
  'maggi': '🍜',
  'mee': '🍜',
  'indomie': '🍜',
  'kuih': '🍡',
  'yogurt': '🥣',
  'milk': '🥛',
  'water': '💧',
  'coffee': '☕',
  'nescaf': '☕',
  'teh': '🧋',
  'tea': '🧋',
  'milo': '🥤',
  'cola': '🥤',
  '100plus': '🥤',
  'juice': '🧃',
  'chocolate': '🍫',
  'chips': '🍟',
  'twisties': '🍟',
  'cracker': '🍘',
  'biscuit': '🍪',
  'oreo': '🍪',
  'pen': '🖊️',
  'pencil': '✏️',
  'highlighter': '🖍️',
  'notebook': '📒',
  'pad': '📝',
  'paper': '📄',
  'sticky': '🗒️',
  'calculator': '🧮',
  'tape': '📏',
  'tissue': '🧻',
  'sanitizer': '🧴',
  'mask': '😷',
  'umbrella': '☂️',
  'batter': '🔋',
  'toothpaste': '🪥',
  'shampoo': '🧴',
};

String productEmoji(Product product) {
  final name = product.name.toLowerCase();
  for (final e in _emojiByKeyword.entries) {
    if (name.contains(e.key)) return e.value;
  }
  return switch (product.category) {
    'Food' => '🍱',
    'Drinks' => '🥤',
    'Snacks' => '🍿',
    'Stationery' => '✏️',
    _ => '🛍️',
  };
}

class ProductImage extends StatelessWidget {
  const ProductImage({
    super.key,
    required this.product,
    this.size = 56,
    this.radius = 12,
    this.picture,
  });

  final Product product;
  final double size;
  final double radius;

  /// A sharper picture than the list one (the product page's front photo).
  final ProductPicture? picture;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _tileColors(context, product),
        ),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        productEmoji(product),
        style: TextStyle(fontSize: size * 0.5, height: 1.1),
      ),
    );
    // While a photo loads: a soft shimmer in the category's colour (not the
    // emoji, which would flash before the photo).
    final loading = Shimmer(
      width: size,
      height: size,
      radius: radius,
      colour: categoryColor(product.category),
    );
    // The photo fades in over [under] once it is ready.
    Widget photo(ProductPicture pic, Widget under) => Image(
      image: pic.image,
      width: size,
      height: size,
      // Whole product visible; cut-out photos look best.
      fit: BoxFit.contain,
      frameBuilder: (_, child, frame, sync) => sync
          ? child
          : Stack(
              alignment: Alignment.center,
              children: [
                if (frame == null) under,
                AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOut,
                  child: child,
                ),
              ],
            ),
      errorBuilder: (_, _, _) => placeholder,
    );
    // Always shown next to the product's name, so screen readers (TalkBack)
    // skip it: the name is read once and the emoji ("cup with straw") not
    // at all. The big picture on the product page is labelled (Product360).
    final small = productPicture(product);
    final shown = picture ?? small;
    return ExcludeSemantics(
      child: shown == null
          ? placeholder
          : ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              // A sharper photo (the product page): the small one stays
              // until it is ready.
              child:
                  small != null && picture != null && picture!.key != small.key
                  ? photo(shown, photo(small, loading))
                  : photo(shown, loading),
            ),
    );
  }
}

/// Category colours for the emoji tile, blended onto the surface so they
/// are solid: the layers behind it in [Product360] must not show through.
List<Color> _tileColors(BuildContext context, Product product) {
  final tint = categoryColor(product.category);
  final base = context.colors.surface;
  final (start, end) = context.isDark ? (0.30, 0.12) : (1.0, 0.45);
  return [
    Color.alphaBlend(tint.withValues(alpha: start), base),
    Color.alphaBlend(tint.withValues(alpha: end), base),
  ];
}

/// In stock / Low / Out of stock (design principle: clear stock status).
class StockBadge extends StatelessWidget {
  const StockBadge({super.key, required this.product, this.showCount = true});

  final Product product;
  final bool showCount;

  @override
  Widget build(BuildContext context) => switch (product.stockStatus) {
    StockStatus.out => Pill(
      label: context.tr('Out of stock'),
      color: AppColors.error,
      icon: Icons.cancel,
    ),
    StockStatus.low => Pill(
      label: showCount
          ? context.tr('Low stock ({count})', {'count': product.stock})
          : context.tr('Low stock'),
      color: context.warning,
      icon: Icons.warning_amber_rounded,
    ),
    StockStatus.inStock => Pill(
      label: showCount
          ? context.tr('In stock ({count})', {'count': product.stock})
          : context.tr('In stock'),
      color: context.brand,
      icon: Icons.check_circle,
    ),
  };
}

class SaveFoodBadge extends StatelessWidget {
  const SaveFoodBadge({super.key});

  @override
  Widget build(BuildContext context) => Pill(
    label: context.tr('DEAL'),
    color: AppColors.accent,
    textColor: AppColors.textOnAccent,
    icon: Icons.local_offer_rounded,
  );
}

/// Effective price, with the normal price struck through on a deal.
class PriceText extends StatelessWidget {
  const PriceText({super.key, required this.product, this.large = false});

  final Product product;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style =
        (large ? theme.textTheme.headlineMedium : theme.textTheme.titleMedium)
            ?.copyWith(fontWeight: FontWeight.w700);
    if (!product.isOnSaveFood) {
      return Text(formatRM(product.priceSen), style: style);
    }
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 6,
      children: [
        Text(
          formatRM(product.saveFoodPriceSen!),
          style: style?.copyWith(color: const Color(0xFFB26A00)),
        ),
        Text(
          formatRM(product.priceSen),
          style: theme.textTheme.bodySmall?.copyWith(
            decoration: TextDecoration.lineThrough,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class ProductTile extends StatelessWidget {
  const ProductTile({
    super.key,
    required this.product,
    this.onTap,
    this.trailing,
    this.showStockCount = true,
    this.heroTag,
    this.titleHeroTag,
  });

  final Product product;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool showStockCount;

  /// The photo flies into the product page under this tag.
  final String? heroTag;

  /// The name flies into the title of the page [onTap] opens (staff).
  final String? titleHeroTag;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Pressable(
      scale: 0.98,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: product.isActive ? 1 : 0.5,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  _HeroPhoto(
                    tag: heroTag,
                    child: ProductImage(product: product),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TitleHero(
                          tag: titleHeroTag,
                          child: Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        PriceText(product: product),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StockBadge(
                              product: product,
                              showCount: showStockCount,
                            ),
                            if (product.isOnSaveFood) const SaveFoodBadge(),
                            if (!product.isActive)
                              Pill(
                                label: context.tr('Disabled'),
                                color: Colors.grey,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small card for the product rows and grid on the student home screen.
/// Deals get a gold border (and the date, for food that expires).
class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
    this.width = 148,
    this.heroTag,
  });

  final Product product;
  final VoidCallback? onTap;

  /// The photo flies into the product page under this tag.
  final String? heroTag;

  /// Null: as wide as its place (a grid cell).
  final double? width;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: width,
      child: Pressable(
        child: Card(
          clipBehavior: Clip.antiAlias,
          shape: product.isOnSaveFood
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppColors.accent, width: 1.5),
                )
              : null,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // The photo on a soft tile in the category's colour.
                  Container(
                    height: 100,
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: categoryColor(product.category)
                          .withValues(alpha: context.isDark ? 0.16 : 0.35),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _HeroPhoto(
                      tag: heroTag,
                      child: ProductImage(product: product, size: 88),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PriceText(product: product),
                              if (product.isOnSaveFood &&
                                  product.expiryDate != null)
                                Text(
                                  expiryLabel(product.expiryDate!),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: context.warning,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      QuickAddButton(product: product),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A product photo that flies to the product page under [tag] (none:
/// stays put).
class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({required this.tag, required this.child});
  final String? tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => tag == null
      ? child
      : Hero(tag: tag!, transitionOnUserGestures: true, child: child);
}

/// The round "+" on product cards: one more of it in the cart, straight
/// from the list (48 px to tap, a smaller circle to see).
class QuickAddButton extends StatefulWidget {
  const QuickAddButton({super.key, required this.product});
  final Product product;

  @override
  State<QuickAddButton> createState() => _QuickAddButtonState();
}

class _QuickAddButtonState extends State<QuickAddButton> {
  /// Shows a tick for a moment after adding.
  bool _added = false;

  void _add() {
    final product = widget.product;
    context.read<CartViewModel>().add(product);
    flyToCart(
      context,
      product,
      message: context.tr('Added {qty} × {name} to cart', {
        'qty': 1,
        'name': product.name,
      }),
    );
    setState(() => _added = true);
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _added = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final inCart = context.select<CartViewModel, int>(
      (c) => c.qtyOf(product.barcode),
    );
    final canAdd = !product.isOutOfStock && inCart < product.stock;
    return Semantics(
      button: true,
      enabled: canAdd,
      label: context.tr('Add {name} to cart', {'name': product.name}),
      excludeSemantics: true,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: canAdd ? _add : null,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _added
                    ? context.eco
                    : canAdd
                    ? context.brand
                    : context.colors.surfaceContainerHighest,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutBack,
                  ),
                  child: child,
                ),
                child: Icon(
                  _added || (inCart > 0 && !canAdd) ? Icons.check : Icons.add,
                  key: ValueKey(_added || (inCart > 0 && !canAdd)),
                  size: 20,
                  color: canAdd || _added
                      ? context.colors.onPrimary
                      : context.colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 999,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.tr('Less'),
            icon: const Icon(Icons.remove),
            onPressed: value > min ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: 36,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: context.tr('More'),
            icon: const Icon(Icons.add),
            onPressed: value < max ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class OrderStatusPill extends StatelessWidget {
  const OrderStatusPill({super.key, required this.order});
  final Order order;

  @override
  Widget build(BuildContext context) => switch (order.status) {
    // A cash pre-order is packed only after it is paid at the counter.
    'pending' when order.needsCounterPayment => Pill(
      label: context.tr('Pay at the counter'),
      color: AppColors.warning,
      icon: Icons.payments_outlined,
    ),
    'pending' => Pill(
      label: context.tr('Pending'),
      color: Color(0xFF1565C0),
      icon: Icons.schedule,
    ),
    'ready' => Pill(
      label: context.tr('Ready for pickup'),
      color: AppColors.accent,
      textColor: AppColors.textOnAccent,
      icon: Icons.shopping_bag,
    ),
    'collected' => Pill(
      label: context.tr('Collected'),
      color: context.brand,
      icon: Icons.check_circle,
    ),
    _ => Pill(
      label: context.tr(
        order.wasNotCollected ? 'Cancelled: not collected' : 'Cancelled',
      ),
      color: AppColors.error,
      icon: Icons.cancel,
    ),
  };
}
