import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/router.dart';
import '../../l10n/strings.dart';
import '../../viewmodels/student/product_list_view_model.dart';
import '../../widgets/cart_button.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/product_widgets.dart';

/// Search / Category: product list with filters ([ProductListViewModel]).
class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key, this.titleHero});

  /// The Home section title that flies into this page's title.
  final Object? titleHero;

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  late final _search = TextEditingController(
    text: context.read<ProductListViewModel>().query,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProductListViewModel>();
    return Scaffold(
      appBar: AppBar(
        title: TitleHero(
          tag: widget.titleHero,
          child: Text(
            vm.saveFoodOnly
                ? context.tr('Special deals')
                : context.tr(vm.category ?? 'Products'),
            // Set here (not only by the app bar) so it looks the same while
            // it flies.
            style: Theme.of(context).appBarTheme.titleTextStyle,
          ),
        ),
        actions: const [CartButton()],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onChanged: vm.search,
              decoration: InputDecoration(
                hintText: context.tr('Search products'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: vm.query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: context.tr('Clear'),
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          vm.search('');
                        },
                      ),
              ),
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              // 48 px left for each chip: Android's minimum tap size.
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                FilterChip(
                  label: Text(context.tr('🏷️ Deals')),
                  selected: vm.saveFoodOnly,
                  onSelected: vm.showSaveFoodOnly,
                ),
                const SizedBox(width: 8),
                FilterChip(
                  label: Text(context.tr('In stock')),
                  selected: vm.inStockOnly,
                  onSelected: vm.showInStockOnly,
                ),
                for (final c in productCategories) ...[
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: Text(context.tr(c)),
                    selected: vm.category == c,
                    onSelected: (v) => vm.showCategory(v ? c : null),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (vm.error != null) return ErrorView(error: vm.error!);
                final items = vm.items;
                if (items == null) return const LoadingView();
                if (items.isEmpty) {
                  return EmptyState(
                    icon: Icons.search_off,
                    title: context.tr('No products found'),
                    message: context.tr('Try another search or category.'),
                  );
                }
                // A grid of product cards (2 on a phone, more on wider
                // screens), each with its photo and a "+" to add it.
                final textScale = MediaQuery.textScalerOf(context).scale(1);
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: gridColumns(context, minTileWidth: 160),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 150 + 76 * textScale,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, i) => FadeSlideIn(
                    delay: stagger(i, stepMs: 40),
                    child: ProductCard(
                      product: items[i],
                      width: null,
                      heroTag: productHeroTag('list', items[i]),
                      onTap: () => openProduct(
                        context,
                        items[i],
                        heroTag: productHeroTag('list', items[i]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
