import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../viewmodels/staff/more_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/preferences_card.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/floating_nav_bar.dart';

/// Staff "More" tab: the profile on top, then the other staff tools as
/// tiles. A tile for one page opens it; a tile for several opens a small
/// sheet to pick from. Counter sale, Close shop and the Restock plan are
/// on the Dashboard, so they are not repeated here ([MoreViewModel]).
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  Future<void> _seed(BuildContext context) async {
    final vm = context.read<MoreViewModel>();
    final ok = await confirm(
      context,
      title: context.tr('Load sample products?'),
      message: context.tr(
        'Adds {count} demo products (food, drinks, snacks, stationery...) '
        'with stock, expiry dates and descriptions. Existing products keep '
        'their stock and prices.',
        {'count': vm.sampleProductCount},
      ),
      confirmLabel: context.tr('Load'),
      cancelLabel: context.tr('Cancel'),
    );
    if (!ok || !context.mounted) return;
    try {
      final result = await vm.loadSampleProducts();
      if (context.mounted) {
        showSnack(
          context,
          result.added > 0
              ? context.tr('Added {count} products.', {'count': result.added})
              : result.described + result.costed > 0
              ? context.tr('Updated {count} sample products.', {
                  'count': result.described + result.costed,
                })
              : context.tr('Sample products already loaded.'),
        );
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _seedHistory(BuildContext context) async {
    final vm = context.read<MoreViewModel>();
    final ok = await confirm(
      context,
      title: context.tr('Load sample sales history?'),
      message: context.tr(
        'Adds 8 weeks of sample closed days (marked "Sample") and marks a '
        'semester break, an exam week and an event week in the Campus '
        'calendar, plus an exam week next week. Load the sample products '
        'first. Days you closed yourself are kept.',
      ),
      confirmLabel: context.tr('Load'),
      cancelLabel: context.tr('Cancel'),
    );
    if (!ok || !context.mounted) return;
    try {
      final added = await vm.loadSampleHistory();
      if (context.mounted) {
        showSnack(
          context,
          context.tr('Added {count} sample days. Open the Money tab.', {
            'count': added,
          }),
        );
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await confirm(
      context,
      title: context.tr('Log out?'),
      message: context.tr('You can log in again any time.'),
      confirmLabel: context.tr('Log out'),
    );
    if (ok && context.mounted) await context.read<AuthViewModel>().signOut();
  }

  /// The small sheet of a tile with several pages: [top] first (e.g. the
  /// language and appearance), then the [links]. A link runs after the
  /// sheet has closed, on this page's [context].
  Future<void> _openSheet(
    BuildContext context,
    String title,
    List<_Link> links, {
    Widget? top,
  }) => showModalBottomSheet<void>(
    context: context,
    // Above the floating bottom bar, not inside the tab.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheet) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
            child: Text(
              title,
              style: Theme.of(sheet).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (top != null) ...[top, const SizedBox(height: 12)],
          Card(
            child: Column(
              children: [
                for (final link in links)
                  ListTile(
                    leading: Icon(link.icon, color: link.color ?? sheet.brand),
                    title: Text(link.title),
                    subtitle: link.subtitle == null
                        ? null
                        : Text(link.subtitle!),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.pop(sheet);
                      link.onTap();
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().user;
    // Crew see their own tools only; money, planning, products and the
    // team are the owner's (the security rules block them too).
    final isOwner = user?.isOwner ?? false;
    final theme = Theme.of(context);

    final dailyTasks = [
      _Link(
        Icons.lock_clock,
        context.tr('Close shop'),
        context.tr('Count the cash and save the day'),
        () => context.push('/staff/close'),
      ),
      _Link(
        Icons.local_shipping_outlined,
        context.tr('Restock plan'),
        context.tr('What to order for the coming week'),
        () => context.push('/staff/restock'),
      ),
      _Link(
        Icons.calendar_month,
        context.tr('Campus calendar'),
        context.tr('Mark exam weeks, semester breaks and events'),
        () => context.push('/staff/calendar'),
      ),
    ];
    final productTools = [
      _Link(
        Icons.inventory_2_outlined,
        context.tr('Products'),
        context.tr('Add, edit, disable, print QR labels'),
        () => context.push('/staff/products'),
      ),
      _Link(
        Icons.notifications_active_outlined,
        context.tr('Alerts'),
        context.tr('Low stock, near expiry, deals'),
        () => context.push('/staff/alerts'),
      ),
      _Link(
        Icons.psychology_outlined,
        context.tr('Teach the AI'),
        context.tr('Words students typed that no product matched'),
        () => context.push('/staff/teach-ai'),
      ),
    ];
    final demoData = [
      _Link(
        Icons.dataset_outlined,
        context.tr('Load sample products'),
        context.tr('For testing and the demo'),
        () => _seed(context),
        color: const Color(0xFF1565C0),
      ),
      _Link(
        Icons.history,
        context.tr('Load sample sales history'),
        context.tr('For the Money tab and the restock plan demo'),
        () => _seedHistory(context),
        color: const Color(0xFF1565C0),
      ),
    ];
    final appLinks = [
      _Link(
        Icons.location_on_outlined,
        context.tr('Find the koperasi'),
        context.tr('Map, opening hours, directions'),
        () => context.push('/shop'),
        color: Colors.blueGrey,
      ),
      _Link(
        Icons.info_outline,
        context.tr('About SmartShop'),
        null,
        () => context.push('/settings'),
        color: Colors.blueGrey,
      ),
    ];
    final settings = _MoreTile(
      icon: Icons.tune_rounded,
      color: const Color(0xFF546E7A),
      title: context.tr('Settings'),
      subtitle: context.tr('Language, dark mode, map, about'),
      opensSheet: true,
      onTap: () => _openSheet(
        context,
        context.tr('Settings'),
        appLinks,
        // Language (English / Bahasa Melayu) and light / dark mode, same
        // as the student Profile.
        top: const PreferencesCard(),
      ),
    );

    final tiles = isOwner
        ? [
            _MoreTile(
              icon: Icons.event_available_rounded,
              color: const Color(0xFF3A57E8),
              title: context.tr('Daily tasks'),
              subtitle: context.tr('Close shop, restock plan, campus calendar'),
              opensSheet: true,
              onTap: () =>
                  _openSheet(context, context.tr('Daily tasks'), dailyTasks),
            ),
            _MoreTile(
              icon: Icons.inventory_2_outlined,
              color: const Color(0xFF8E24AA),
              title: context.tr('Products'),
              subtitle: context.tr('Add, edit, QR labels and alerts'),
              opensSheet: true,
              onTap: () =>
                  _openSheet(context, context.tr('Products'), productTools),
            ),
            _MoreTile(
              icon: Icons.bar_chart_rounded,
              color: const Color(0xFF2E7D32),
              title: context.tr('Reports'),
              subtitle: context.tr('Sales chart, top products, green impact'),
              onTap: () => context.push('/staff/reports'),
            ),
            _MoreTile(
              icon: Icons.group_add_outlined,
              color: const Color(0xFFB26A00),
              title: context.tr('Team'),
              subtitle: context.tr('Owners and part-time crew'),
              onTap: () => context.push('/staff/accounts'),
            ),
            settings,
            _MoreTile(
              icon: Icons.dataset_outlined,
              color: const Color(0xFF1565C0),
              title: context.tr('Demo data'),
              subtitle: context.tr('Sample products and sales history'),
              opensSheet: true,
              onTap: () =>
                  _openSheet(context, context.tr('Demo data'), demoData),
            ),
          ]
        : [
            _MoreTile(
              icon: Icons.shopping_bag_outlined,
              color: const Color(0xFF3A57E8),
              title: context.tr('Shop as student'),
              subtitle: context.tr(
                'Pre-order, AI Budget Planner, green points',
              ),
              onTap: () => context.go('/home'),
            ),
            _MoreTile(
              icon: Icons.qr_code_2,
              color: const Color(0xFF8E24AA),
              title: context.tr('QR labels'),
              subtitle: context.tr('For items without a barcode'),
              onTap: () => context.push('/staff/products'),
            ),
            _MoreTile(
              icon: Icons.notifications_active_outlined,
              color: const Color(0xFFB26A00),
              title: context.tr('Alerts'),
              subtitle: context.tr('Low stock, near expiry, deals'),
              onTap: () => context.push('/staff/alerts'),
            ),
            settings,
          ];
    final columns = gridColumns(context, minTileWidth: 160);

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('More'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + context.navBarRoom),
        children: [
          FadeSlideIn(
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                leading: UserAvatar(name: user?.name ?? '', photo: user?.photo),
                title: Text(
                  user?.name ?? '',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '${user?.email ?? ''} · '
                  '${context.tr(isOwner ? 'Koperasi staff' : 'Crew (part-time)')}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/staff/profile'),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Rows of [columns] tiles, each row as tall as its tallest tile
          // (the text grows with the phone's font size).
          for (var i = 0; i < tiles.length; i += columns)
            FadeSlideIn(
              delay: stagger(i ~/ columns, stepMs: 60),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = i; j < i + columns; j++) ...[
                        if (j > i) const SizedBox(width: 10),
                        Expanded(
                          child: j < tiles.length
                              ? tiles[j]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
            label: Text(context.tr('Log out')),
          ),
        ],
      ),
    );
  }
}

/// One page in a tile's sheet.
class _Link {
  const _Link(this.icon, this.title, this.subtitle, this.onTap, {this.color});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final Color? color;
}

/// A tile in the More grid: a tinted icon, the title and what is inside.
/// [opensSheet]: it holds several pages (arrow up) instead of one (arrow
/// right).
class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.opensSheet = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool opensSheet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = context.isDark
        ? Color.lerp(color, Colors.white, 0.35)!
        : color;
    return Pressable(
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: tint.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(icon, color: tint, size: 24),
                    ),
                    const Spacer(),
                    Icon(
                      opensSheet
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.chevron_right_rounded,
                      size: 22,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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
