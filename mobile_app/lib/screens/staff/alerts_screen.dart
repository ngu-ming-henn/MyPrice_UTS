import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../core/utils/points.dart';
import '../../l10n/strings.dart';
import '../../models/product.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/staff/alerts_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/product_widgets.dart';
import '../../widgets/whatsapp_send.dart';

/// Low stock and near expiry; set the Save Food price from here, and (the
/// owner) send either list on WhatsApp to one of the crew
/// ([AlertsViewModel]).
class AlertsScreen extends StatefulWidget {
  const AlertsScreen({super.key, this.initialTab = 0, this.titleHero});
  final int initialTab;

  /// The dashboard card's label that flies into this page's title.
  final Object? titleHero;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  AlertsViewModel get _vm => context.read<AlertsViewModel>();

  Future<void> _setSaveFood(Product p) async {
    final controller = TextEditingController(
      text: senToInput(
        p.saveFoodPriceSen ?? suggestedSaveFoodPriceSen(p.priceSen),
      ),
    );
    final form = GlobalKey<FormState>();
    final price = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('Deal price')),
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('{name}\nNormal price {price}', {
                  'name': p.name,
                  'price': formatRM(p.priceSen),
                }),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  prefixText: 'RM ',
                  labelText: context.tr('Deal price'),
                ),
                validator: (v) {
                  final sen = parseRMToSen(v ?? '');
                  if (sen == null || sen <= 0) {
                    return context.tr('Enter a price, e.g. 2.50');
                  }
                  if (sen >= p.priceSen) {
                    return context.tr('Must be lower than the normal price');
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('Suggested: 30% off'),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 44)),
            onPressed: () {
              if (form.currentState!.validate()) {
                Navigator.pop(ctx, parseRMToSen(controller.text));
              }
            },
            child: Text(context.tr('Start deal')),
          ),
        ],
      ),
    );
    if (price == null || !mounted) return;
    try {
      await _vm.startSaveFood(p, price);
      if (mounted) {
        showSnack(
          context,
          context.tr('{name} is now on special deal: {price}', {
            'name': p.name,
            'price': formatRM(price),
          }),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  /// The list on the open tab ([tab] 0: low stock, 1: near expiry) to one
  /// of the crew, or anyone, on WhatsApp.
  Future<void> _sendList(int tab) async {
    final low = tab == 0;
    final count = low ? _vm.lowStock.length : _vm.nearExpiry.length;
    if (count == 0) {
      showSnack(context, context.tr('Nothing on this list to send.'));
      return;
    }
    await sendOnWhatsApp(
      context,
      title: low
          ? context.tr('Send {count} low-stock items on WhatsApp', {
              'count': count,
            })
          : context.tr('Send {count} near-expiry items on WhatsApp', {
              'count': count,
            }),
      team: _vm.team,
      savePhone: _vm.savePhone,
      message: (to) =>
          low ? _vm.lowStockMessage(to: to) : _vm.nearExpiryMessage(to: to),
    );
  }

  Future<void> _endDeal(Product p) async {
    try {
      await _vm.endSaveFood(p);
      if (mounted) {
        showSnack(
          context,
          context.tr('Deal ended for {name}', {'name': p.name}),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _writeOff(Product p) async {
    final controller = TextEditingController(text: '${p.stock}');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('Write off expired stock')),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: context.tr('Quantity thrown away'),
            helperText: context.tr('In stock: {count}', {'count': p.stock}),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(48, 44)),
            onPressed: () => Navigator.pop(ctx, int.tryParse(controller.text)),
            child: Text(context.tr('Write off')),
          ),
        ],
      ),
    );
    if (qty == null || qty <= 0 || !mounted) return;
    try {
      await _vm.writeOff(p, qty);
      if (mounted) {
        showSnack(
          context,
          context.tr('{qty} × {name} written off as expired.', {
            'qty': qty,
            'name': p.name,
          }),
        );
      }
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AlertsViewModel>();
    final low = vm.lowStock;
    final expiry = vm.nearExpiry;
    final isOwner = context.read<AuthViewModel>().isOwner;
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: TitleHero(
            tag: widget.titleHero,
            child: Text(
              context.tr('Alerts'),
              style: Theme.of(context).appBarTheme.titleTextStyle,
            ),
          ),
          actions: [
            if (isOwner && !vm.loading)
              // Below the tab controller, to know which list is open.
              Builder(
                builder: (context) => IconButton(
                  tooltip: context.tr('Send this list on WhatsApp'),
                  icon: const Icon(Icons.send),
                  onPressed: () =>
                      _sendList(DefaultTabController.of(context).index),
                ),
              ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(
                text: context.tr('Low stock ({count})', {'count': low.length}),
              ),
              Tab(
                text: context.tr('Near expiry ({count})', {
                  'count': expiry.length,
                }),
              ),
            ],
          ),
        ),
        body: vm.error != null
            ? ErrorView(error: vm.error!)
            : vm.loading
            ? const LoadingView()
            : TabBarView(children: [_lowStock(low), _nearExpiry(expiry)]),
      ),
    );
  }

  Widget _lowStock(List<Product> items) {
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.check_circle_outline,
        title: context.tr('All products are well stocked'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final p = items[i];
        return ProductTile(
          product: p,
          trailing: Column(
            children: [
              Text(
                context.tr('min {count}', {'count': p.lowStockThreshold}),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton(
                onPressed: () => context.go(
                  '/staff/stock?code=${Uri.encodeQueryComponent(p.barcode)}',
                ),
                child: Text(context.tr('Stock in')),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _nearExpiry(List<Product> items) {
    if (items.isEmpty) {
      return EmptyState(
        icon: Icons.check_circle_outline,
        title: context.tr('Nothing near expiry'),
        message: context.tr('Products expiring within {days} days show here.', {
          'days': AppRules.nearExpiryDays,
        }),
      );
    }
    // Save Food prices are the owner's call; crew can still write off.
    final isOwner = context.read<AuthViewModel>().isOwner;
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final p = items[i];
        final expired = p.isExpired();
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ProductImage(product: p, size: 48),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            context.tr('{count} in stock · {date}', {
                              'count': p.stock,
                              'date': formatDate(p.expiryDate!),
                            }),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Pill(
                                label: expiryLabel(p.expiryDate!),
                                color: expired
                                    ? AppColors.error
                                    : AppColors.warning,
                                icon: Icons.timer_outlined,
                              ),
                              if (p.isOnSaveFood)
                                Pill(
                                  label: context.tr('Deal {price}', {
                                    'price': formatRM(p.saveFoodPriceSen!),
                                  }),
                                  color: AppColors.accent,
                                  textColor: AppColors.textOnAccent,
                                  icon: Icons.local_offer_rounded,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  children: [
                    if (expired)
                      FilledButton.tonalIcon(
                        onPressed: () => _writeOff(p),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(context.tr('Write off')),
                      )
                    else if (isOwner) ...[
                      if (p.isOnSaveFood)
                        TextButton(
                          onPressed: () => _endDeal(p),
                          child: Text(context.tr('End deal')),
                        ),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: AppColors.textOnAccent,
                          minimumSize: const Size(48, 44),
                        ),
                        onPressed: () => _setSaveFood(p),
                        icon: const Icon(Icons.local_offer_rounded),
                        label: Text(
                          context.tr(
                            p.isOnSaveFood ? 'Change price' : 'Set deal price',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
