import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/product.dart';
import '../../models/product_photo.dart';
import '../../viewmodels/cart_view_model.dart';
import '../../viewmodels/student/product_detail_view_model.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/cart_fly.dart';
import '../../widgets/common.dart';
import '../../widgets/cutout_image.dart';
import '../../widgets/product_sides_viewer.dart';
import '../../widgets/product_widgets.dart';

/// One product: a big photo (swipe for the other sides the owner snapped),
/// price, stock, details, and an "Add to cart" bar at the bottom
/// ([ProductDetailViewModel]). The photo flies in from the card that was
/// tapped ([heroTag]) and back into it.
class ProductDetailScreen extends StatelessWidget {
  const ProductDetailScreen({super.key, this.heroTag});

  final String? heroTag;

  /// Adds the chosen quantity; the item flies from [from] (the button) into
  /// the cart icon. False when everything is in the cart already.
  bool _addToCart(BuildContext context, BuildContext from, Product product) {
    final added = context.read<ProductDetailViewModel>().addToCart();
    if (added > 0) {
      flyToCart(
        from,
        product,
        message: context.tr('Added {qty} × {name} to cart', {
          'qty': added,
          'name': product.name,
        }),
      );
      return true;
    } else {
      showSnack(
        context,
        context.tr('You already have all {count} in your cart.', {
          'count': product.stock,
        }),
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProductDetailViewModel>();
    final product = vm.product;
    return Scaffold(
      appBar: AppBar(
        title: Text(product?.name ?? context.tr('Product')),
        actions: const [CartButton()],
      ),
      body: vm.error != null
          ? ErrorView(error: vm.error!)
          : vm.loading
          ? const LoadingView()
          : product == null
          ? EmptyState(
              icon: Icons.search_off,
              title: context.tr('Product not found — ask staff'),
              message: context.tr('Code: {code}', {'code': vm.code}),
              action: OutlinedButton(
                onPressed: () => context.pop(),
                child: Text(context.tr('Scan again')),
              ),
            )
          : _details(context, vm, product),
      bottomNavigationBar: product == null
          ? null
          : _AddToCartBar(
              product: product,
              onAdd: (from) => _addToCart(context, from, product),
            ),
    );
  }

  Widget _details(
    BuildContext context,
    ProductDetailViewModel vm,
    Product product,
  ) {
    final theme = Theme.of(context);
    final sides = <(String, ProductPicture)>[
      for (final side in productSides)
        if (vm.sides[side] case final photo?)
          (
            side,
            (
              image: CutoutImage(
                photo,
                cacheKey: '${product.barcode}/$side/${product.photoVersion}',
              ),
              key: '${product.barcode}/$side/${product.photoVersion}',
            ),
          ),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        // The photo on a soft card in the category's colour.
        Container(
          padding: const EdgeInsets.symmetric(vertical: 20),
          decoration: BoxDecoration(
            color: categoryColor(product.category)
                .withValues(alpha: context.isDark ? 0.16 : 0.4),
            borderRadius: BorderRadius.circular(28),
          ),
          child: Stack(
            children: [
              Center(
                child: Hero(
                  tag: heroTag ?? 'product/page/${product.barcode}',
                  // Also when swiping back.
                  transitionOnUserGestures: true,
                  // The other sides arrive a moment later: fade to them.
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    child: sides.length >= 2
                        ? ProductSidesViewer(
                            key: const ValueKey('sides'),
                            product: product,
                            sides: sides,
                          )
                        : ProductImage(
                            key: const ValueKey('photo'),
                            product: product,
                            size: 220,
                            radius: 24,
                            picture: sides.isEmpty ? null : sides.first.$2,
                          ),
                  ),
                ),
              ),
              if (product.isOnSaveFood)
                const Positioned(left: 16, top: 0, child: SaveFoodBadge()),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text(
          product.name,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          context.tr(product.category),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            // The price in a soft gold pill.
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(
                  alpha: context.isDark ? 0.22 : 0.28,
                ),
                borderRadius: BorderRadius.circular(999),
              ),
              child: PriceText(product: product, large: true),
            ),
            StockBadge(product: product),
          ],
        ),
        if (product.description != null) ...[
          const SizedBox(height: 16),
          _InfoCard(
            icon: Icons.info_outline,
            title: context.tr('About this product'),
            // Sample descriptions have a Malay entry; text typed by staff
            // has none and is shown as written.
            text: context.tr(product.description!),
          ),
        ],
        if (product.ingredients != null) ...[
          const SizedBox(height: 16),
          _InfoCard(
            icon: Icons.list_alt,
            title: context.tr('Ingredients'),
            // As printed on the pack.
            text: product.ingredients!,
          ),
        ],
        if (product.isOnSaveFood) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.15),
              border: Border.all(color: AppColors.accent),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🏷️ ${context.tr('Deal price')}: ${formatRM(product.saveFoodPriceSen!)}',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (product.expiryDate != null)
                  Text(
                    context.tr('Expires: {date} ({label})', {
                      'date': formatDate(product.expiryDate!),
                      'label': expiryLabel(product.expiryDate!).toLowerCase(),
                    }),
                  ),
                // Any product can be on a deal; food near its date also
                // means less food thrown away.
                Text(
                  product.expiryDate != null
                      ? context.tr(
                          'You save {saving} and earn +{points} green points each. '
                          'Thanks for helping reduce food waste!',
                          {
                            'saving': formatRM(product.saveFoodSavingSen),
                            'points': AppRules.pointsPerSaveFoodItem,
                          },
                        )
                      : context.tr(
                          'You save {saving} and earn +{points} green points each.',
                          {
                            'saving': formatRM(product.saveFoodSavingSen),
                            'points': AppRules.pointsPerSaveFoodItem,
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          context.tr(
            'Pre-order now. Pay in the app, or in cash at the counter before '
            'we pack it.',
          ),
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// "− 2 +" and "Add to cart", always at the bottom of the screen.
class _AddToCartBar extends StatefulWidget {
  const _AddToCartBar({required this.product, required this.onAdd});

  final Product product;
  final bool Function(BuildContext from) onAdd;

  @override
  State<_AddToCartBar> createState() => _AddToCartBarState();
}

class _AddToCartBarState extends State<_AddToCartBar> {
  /// "Added to cart" for a moment after adding.
  bool _added = false;

  void _add(BuildContext from) {
    if (!widget.onAdd(from)) return;
    setState(() => _added = true);
    Future<void>.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _added = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final theme = Theme.of(context);
    final vm = context.watch<ProductDetailViewModel>();
    final inCart = context.select<CartViewModel, int>(
      (c) => c.qtyOf(product.barcode),
    );
    final canAdd = product.stock - inCart;
    final qty = vm.qty.clamp(1, canAdd < 1 ? 1 : canAdd);
    return Material(
      color: theme.colorScheme.surface,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.2),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (inCart > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    context.tr('In your cart: {count}', {'count': inCart}),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              Row(
                children: [
                  QtyStepper(
                    value: qty,
                    max: canAdd < 1 ? 1 : canAdd,
                    onChanged: canAdd < 1 ? (_) {} : vm.setQty,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Builder(
                      builder: (button) => FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _added ? context.eco : null,
                          foregroundColor: _added ? Colors.white : null,
                          minimumSize: const Size.fromHeight(52),
                        ),
                        onPressed: canAdd < 1 && !_added
                            ? null
                            : _added
                            ? () {}
                            : () => _add(button),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 280),
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0, 0.4),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: Row(
                            key: ValueKey(_added),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _added
                                    ? Icons.check_circle_rounded
                                    : Icons.shopping_basket_outlined,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  context.tr(
                                    _added
                                        ? 'Added to cart'
                                        : product.isOutOfStock
                                        ? 'Out of stock'
                                        : canAdd < 1
                                        ? 'All in cart'
                                        : 'Add to cart',
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled card of text on the product page ("About this product",
/// "Ingredients").
class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: context.brand),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}
