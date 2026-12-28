import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/staff/dashboard_view_model.dart';
import '../../widgets/brand.dart';
import '../../widgets/closing_widgets.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/floating_nav_bar.dart';

/// Today's sales, pending orders, low-stock count, near-expiry count.
/// All numbers come from [DashboardViewModel] and update live.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    final user = context.watch<AuthViewModel>().user;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Dashboard'))),
      body: Builder(
        builder: (context) {
          if (vm.error != null) return ErrorView(error: vm.error!);
          final todayOrders = vm.todaySales;
          final columns = gridColumns(context, minTileWidth: 160);
          // Card height grows with the phone's text size (icon + value +
          // 2-line label), so big text never overflows.
          final textScale = MediaQuery.textScalerOf(context).scale(1);

          return ListView(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + context.navBarRoom),
            children: [
              Text(
                context.tr('Hello, {name} 👋', {
                  'name': user?.name.split(' ').first ?? '',
                }),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                formatDate(DateTime.now()),
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              if (vm.shopIsEmpty && vm.isOwner)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: _EmptyShopCard(),
                ),
              // Crew without a number: the owner cannot WhatsApp them.
              if (!vm.isOwner && (user?.phone ?? '').trim().isEmpty)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: _AddPhoneCard(),
                ),
              FadeSlideIn(
                child: GridView(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 88 + 66 * textScale,
                  ),
                  shrinkWrap: true,
                  // Without it the grid adds the floating bottom bar's room
                  // under itself: a big gap above Close shop.
                  padding: EdgeInsets.zero,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    StatCard(
                      label: context.tr("Today's sales ({count} orders)", {
                        'count': todayOrders.length,
                      }),
                      value: formatRM(vm.salesTodaySen),
                      icon: Icons.payments_outlined,
                      color: context.brand,
                      // The Money tab is the owner's.
                      onTap: vm.isOwner
                          ? () => context.go('/staff/money')
                          : null,
                    ),
                    StatCard(
                      label: context.tr('Pending orders · {ready} ready', {
                        'ready': vm.readyCount,
                      }),
                      value: '${vm.pendingCount}',
                      icon: Icons.pending_actions,
                      color: const Color(0xFF1565C0),
                      onTap: () => context.go('/staff/orders'),
                    ),
                    // Their labels fly into the Alerts title (like
                    // "See all" for students).
                    StatCard(
                      label: context.tr('Low stock'),
                      value: '${vm.lowStockCount}',
                      icon: Icons.warning_amber_rounded,
                      color: AppColors.warning,
                      heroTag: 'staff/card/low',
                      onTap: () => context.push(
                        '/staff/alerts',
                        extra: 'staff/card/low',
                      ),
                    ),
                    StatCard(
                      label: context.tr('Near expiry'),
                      value: '${vm.nearExpiryCount}',
                      icon: Icons.timer_outlined,
                      color: const Color(0xFFB26A00),
                      heroTag: 'staff/card/expiry',
                      onTap: () => context.push(
                        '/staff/alerts?tab=expiry',
                        extra: 'staff/card/expiry',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (vm.isOwner)
                const FadeSlideIn(
                  delay: Duration(milliseconds: 80),
                  child: Column(
                    children: [_CloseShopCard(), _RestockPlanCard()],
                  ),
                ),
              SectionHeader(title: context.tr('Quick actions')),
              FadeSlideIn(
                delay: const Duration(milliseconds: 150),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 14,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _QuickAction(
                          icon: Icons.point_of_sale,
                          color: const Color(0xFF3A57E8),
                          label: context.tr('Counter sale'),
                          heroTag: 'staff/quick/counter',
                          onTap: () => context.push(
                            '/staff/counter',
                            extra: 'staff/quick/counter',
                          ),
                        ),
                        // Add stock (more of a product the shop sells) and
                        // Pickup open the camera straight away (the bottom
                        // bar opens the same tabs without it). Add product
                        // is for a new product.
                        _QuickAction(
                          icon: Icons.move_to_inbox,
                          color: const Color(0xFF2E7D32),
                          label: context.tr('Add stock'),
                          onTap: () => context.go('/staff/stock?scan=1'),
                        ),
                        _QuickAction(
                          icon: Icons.qr_code_scanner,
                          color: const Color(0xFFB26A00),
                          label: context.tr('Pickup'),
                          onTap: () => context.go('/staff/orders?scan=1'),
                        ),
                        if (vm.isOwner)
                          _QuickAction(
                            icon: Icons.add_box_outlined,
                            color: const Color(0xFF8E24AA),
                            label: context.tr('Add product'),
                            heroTag: 'staff/quick/new',
                            onTap: () => context.push(
                              '/staff/product-new',
                              extra: 'staff/quick/new',
                            ),
                          )
                        else
                          _QuickAction(
                            icon: Icons.notifications_active_outlined,
                            color: const Color(0xFF8E24AA),
                            label: context.tr('Alerts'),
                            heroTag: 'staff/quick/alerts',
                            onTap: () => context.push(
                              '/staff/alerts',
                              extra: 'staff/quick/alerts',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              SectionHeader(title: context.tr("Today's sales")),
              if (vm.loadingSales)
                const LoadingView()
              else if (todayOrders.isEmpty)
                Card(
                  child: ListTile(
                    leading: Icon(Icons.receipt_long_outlined),
                    title: Text(context.tr('No sales yet today')),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (final o in todayOrders.take(8))
                        ListTile(
                          onTap: () => context.push('/receipt/${o.id}'),
                          leading: Icon(
                            o.isPreorder
                                ? Icons.shopping_bag_outlined
                                : Icons.point_of_sale,
                          ),
                          title: Text(
                            '${o.customerName ?? context.tr('Walk-in')} · '
                            '${context.tr('{count} item(s)', {'count': o.itemCount})}',
                          ),
                          subtitle: Text(
                            '${formatTime(o.collectedAt ?? o.sortTime)} · '
                            '${context.tr(o.isPreorder ? 'Pre-order' : 'Counter')}',
                          ),
                          trailing: Text(
                            formatRM(o.totalSen),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// "Close shop" at the end of the day; once closed, the day's result.
class _CloseShopCard extends StatelessWidget {
  const _CloseShopCard();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    if (!vm.closingLoaded) return const SizedBox.shrink();
    final closed = vm.closedToday;
    if (closed != null) {
      return Card(
        child: ListTile(
          leading: Icon(Icons.lock, color: context.eco),
          title: Text(
            context.tr('Shop closed at {time}', {
              'time': formatTime(closed.closedAt ?? DateTime.now()),
            }),
          ),
          subtitle: Text(
            context.tr('Sales {sales} · Profit {profit}', {
              'sales': formatRM(closed.salesSen),
              'profit': formatRM(closed.profitSen),
            }),
          ),
          trailing: CashCheckPill(closing: closed, compact: true),
          onTap: () => context.push('/staff/close'),
        ),
      );
    }
    final due = vm.closeShopDue;
    return Card(
      color: due ? AppColors.warning.withValues(alpha: 0.12) : null,
      child: ListTile(
        leading: Icon(
          Icons.lock_clock,
          color: due ? AppColors.warning : context.brand,
        ),
        title: Text(
          due
              ? context.tr("It's closing time: close shop")
              : context.tr('Close shop'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          context.tr("Count the cash in the drawer and save today's summary."),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/staff/close'),
      ),
    );
  }
}

/// What to order before the supplier comes, from the restock forecast.
class _RestockPlanCard extends StatelessWidget {
  const _RestockPlanCard();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<DashboardViewModel>();
    if (vm.shopIsEmpty) return const SizedBox.shrink();
    final plan = vm.restockPlan;
    final count = plan.lines.length;
    final special = plan.specialType;
    final from = plan.specialFrom;
    // Apart from the Close shop card above it, like the cards in the grid.
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: ListTile(
        leading: Icon(Icons.local_shipping_outlined, color: context.brand),
        title: Text(
          count == 0
              ? context.tr('Restock plan: nothing to order')
              : context.tr('Restock plan: {count} item(s) to order', {
                  'count': count,
                }),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          special != null && from != null
              ? context.tr('{week} from {date}', {
                  'week': context.tr(WeekType.label(special)),
                  'date': dateFormat('EEE d MMM').format(from),
                })
              : plan.hasHistory
              ? context.tr(
                  'For the next {days} days, from your sales history',
                  {'days': AppRules.restockCoverDays},
                )
              : context.tr(
                  'Close the shop every day to build the sales history.',
                ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/staff/restock'),
      ),
    );
  }
}

/// Shown while the shop has no products: one tap loads the demo catalogue.
/// Asks crew for their WhatsApp number, so the owner can send them restock
/// and alert lists straight to their chat.
class _AddPhoneCard extends StatelessWidget {
  const _AddPhoneCard();

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      child: Card(
        color: context.colors.secondaryContainer,
        child: ListTile(
          leading: Icon(Icons.phone_iphone, color: context.brand),
          title: Text(
            context.tr('Add your WhatsApp number'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            context.tr('So the owner can send you restock lists.'),
          ),
          trailing: Icon(Icons.chevron_right, color: context.brand),
          onTap: () => context.push('/account/edit'),
        ),
      ),
    );
  }
}

class _EmptyShopCard extends StatelessWidget {
  const _EmptyShopCard();

  Future<void> _load(BuildContext context) async {
    try {
      final added = await context
          .read<DashboardViewModel>()
          .loadSampleProducts();
      if (context.mounted) {
        showSnack(
          context,
          context.tr('Added {count} products.', {'count': added}),
        );
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<DashboardViewModel>();
    return FadeSlideIn(
      child: Card(
        color: context.colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Floating(
                    child: Text('📦', style: TextStyle(fontSize: 34)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Your shop is empty'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          context.tr(
                            'Add {count} sample products (food, drinks, snacks, stationery...) to try the app.',
                            {'count': vm.sampleProductCount},
                          ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GradientButton(
                label: context.tr('Load sample products'),
                icon: Icons.inventory_2_outlined,
                busy: vm.busy,
                onPressed: () => _load(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the four actions in the Quick actions card: a tinted round icon
/// with the label under it. All four share the row equally.
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
    this.heroTag,
  });
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  /// The label flies into the title of the page it opens.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final tint = context.isDark
        ? Color.lerp(color, Colors.white, 0.35)!
        : color;
    return Expanded(
      child: Pressable(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: tint, size: 28),
                ),
                const SizedBox(height: 8),
                TitleHero(
                  tag: heroTag,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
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
