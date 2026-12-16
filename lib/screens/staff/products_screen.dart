import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router.dart' show ProductLink;
import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../models/product.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/staff/products_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/product_widgets.dart';
import '../common/scanner_page.dart';

/// Products: add / edit / disable; scan a barcode to fill in
/// ([ProductsViewModel]). Crew only look up products and print QR labels.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  Future<void> _add() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: Text(context.tr('Scan the barcode')),
              subtitle: Text(context.tr('Most packaged products')),
              onTap: () => Navigator.pop(ctx, 'scan'),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text(context.tr('No barcode')),
              subtitle: Text(
                context.tr('Kuih, bread, loose stationery: we make a QR label'),
              ),
              onTap: () => Navigator.pop(ctx, 'none'),
            ),
            ListTile(
              leading: const Icon(Icons.keyboard),
              title: Text(context.tr('Type the barcode')),
              onTap: () => Navigator.pop(ctx, 'type'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'scan':
        final code = await scanCode(
          context,
          title: context.tr('Scan new product'),
        );
        if (code != null && mounted) {
          await context.push(
            '/staff/product-new?barcode=${Uri.encodeQueryComponent(code)}',
          );
        }
      case 'none':
        await context.push('/staff/product-new?barcode=generate');
      default:
        await context.push('/staff/product-new');
    }
  }

  Future<void> _toggleActive(Product p) async {
    try {
      await context.read<ProductsViewModel>().toggleActive(p);
      if (mounted) {
        showSnack(
          context,
          context.tr(p.isActive ? '{name} disabled' : '{name} enabled', {
            'name': p.name,
          }),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete(Product p) async {
    final ok = await confirm(
      context,
      title: context.tr('Delete {name}?', {'name': p.name}),
      message: context.tr(
        'It is removed for good, with its photos and cost price. Past orders '
        'and receipts keep their copy. To hide it for a while, use Disable '
        'instead.',
      ),
      confirmLabel: context.tr('Delete'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await context.read<ProductsViewModel>().delete(p);
      if (mounted) {
        showSnack(context, context.tr('{name} deleted', {'name': p.name}));
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProductsViewModel>();
    final isOwner = context.select<AuthViewModel, bool>((a) => a.isOwner);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Products'))),
      floatingActionButton: isOwner
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(context.tr('Add product')),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              decoration: InputDecoration(
                hintText: context.tr('Search by name or code'),
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: vm.search,
            ),
          ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              // 48 px left for each chip: Android's minimum tap size.
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              children: [
                for (final (f, label) in const [
                  (ProductFilter.all, 'All'),
                  (ProductFilter.lowStock, 'Low stock'),
                  (ProductFilter.noBarcode, 'No barcode (QR label)'),
                  (ProductFilter.disabled, 'Disabled'),
                ]) ...[
                  ChoiceChip(
                    label: Text(context.tr(label)),
                    selected: vm.filter == f,
                    onSelected: (_) => vm.show(f),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                if (vm.error != null) return ErrorView(error: vm.error!);
                if (vm.loading) return const LoadingView();
                final items = vm.items;
                if (items.isEmpty) {
                  return EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: context.tr(
                      vm.shopIsEmpty ? 'No products yet' : 'No matches',
                    ),
                    message: vm.shopIsEmpty
                        ? context.tr(
                            'Add products, or load the sample catalogue from More.',
                          )
                        : null,
                  );
                }
                // The owner gets a hint line first: tap a product to edit.
                final hint = isOwner ? 1 : 0;
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: items.length + hint,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    if (i < hint) {
                      return Text(
                        context.tr(
                          'Tap a product to edit its name, price, stock level, '
                          'expiry date or photos.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      );
                    }
                    final p = items[i - hint];
                    final code = Uri.encodeComponent(p.barcode);
                    if (!isOwner) {
                      return ProductTile(
                        product: p,
                        onTap: () => context.push('/staff/label/$code'),
                        trailing: IconButton(
                          tooltip: context.tr('QR label'),
                          icon: const Icon(Icons.qr_code_2),
                          onPressed: () => context.push('/staff/label/$code'),
                        ),
                      );
                    }
                    // Its name flies into the edit page's title.
                    final tag = 'staff/name/${p.barcode}';
                    void edit() => context.push(
                      '/staff/product/$code',
                      extra: ProductLink(product: p, heroTag: tag),
                    );
                    return ProductTile(
                      product: p,
                      titleHeroTag: tag,
                      onTap: edit,
                      trailing: PopupMenuButton<String>(
                        tooltip: context.tr('More'),
                        onSelected: (v) {
                          if (v == 'edit') {
                            edit();
                          } else if (v == 'label') {
                            context.push('/staff/label/$code');
                          } else if (v == 'toggle') {
                            _toggleActive(p);
                          } else if (v == 'delete') {
                            _delete(p);
                          }
                        },
                        itemBuilder: (_) => [
                          // Name, price, stock level, expiry and photos.
                          PopupMenuItem(
                            value: 'edit',
                            child: Text(context.tr('Edit')),
                          ),
                          PopupMenuItem(
                            value: 'label',
                            child: Text(context.tr('QR label')),
                          ),
                          PopupMenuItem(
                            value: 'toggle',
                            child: Text(
                              context.tr(p.isActive ? 'Disable' : 'Enable'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text(
                              context.tr('Delete'),
                              style: const TextStyle(color: AppColors.error),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
