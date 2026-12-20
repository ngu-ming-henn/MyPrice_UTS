import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/viewmodels/auth_view_model.dart';
import 'package:smartshop/widgets/brand.dart';
import 'package:smartshop/widgets/common.dart';

import '../viewmodels/admin_settings_view_model.dart';

/// The pages in the side menu.
const adminPages = [
  (
    path: '/',
    label: 'Dashboard',
    icon: Icons.space_dashboard_outlined,
    selected: Icons.space_dashboard,
  ),
  (
    path: '/users',
    label: 'Users',
    icon: Icons.people_outline,
    selected: Icons.people,
  ),
  (
    path: '/analytics',
    label: 'Analytics',
    icon: Icons.insights_outlined,
    selected: Icons.insights,
  ),
];

/// Narrower than this (a phone), the menu is a drawer.
const drawerBelow = 720.0;

/// Narrower than this (a tablet), the menu starts folded to icons until the
/// admin opens it; on a laptop it starts open.
const foldBelow = 1200.0;

const menuOpenWidth = 248.0;
const menuFoldedWidth = 76.0;
const _menuAnimation = Duration(milliseconds: 280);

/// Every page of the Web Admin: a side menu that folds to icons (a drawer
/// on a phone), a top bar with the light / dark switch, the admin's name
/// and Log out, and the page.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  int get _index {
    for (var i = adminPages.length - 1; i > 0; i--) {
      if (location.startsWith(adminPages[i].path)) return i;
    }
    return 0;
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await confirm(
      context,
      title: 'Log out?',
      message: 'You can log in again any time.',
      confirmLabel: 'Log out',
      cancelLabel: 'Cancel',
    );
    if (ok && context.mounted) await context.read<AuthViewModel>().signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();
    final settings = context.watch<AdminSettingsViewModel>();
    final user = auth.user;
    if (auth.status != AuthStatus.signedIn) {
      return const Scaffold(body: LoadingView());
    }
    if (user == null || !user.isAdmin) {
      return _NotAdmin(onLogout: () => context.read<AuthViewModel>().signOut());
    }
    final width = MediaQuery.sizeOf(context).width;
    final phone = width < drawerBelow;
    final folded = !phone && (settings.menuFolded ?? width < foldBelow);
    final theme = Theme.of(context);
    final page = adminPages[_index];
    final name = user.name.isEmpty ? user.email : user.name;
    void go(int i) {
      if (phone) Navigator.of(context).maybePop();
      context.go(adminPages[i].path);
    }

    final appBar = AppBar(
      automaticallyImplyLeading: phone,
      leading: phone
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: 8),
              child: IconButton(
                tooltip: folded ? 'Open the menu' : 'Fold the menu',
                onPressed: () => settings.setMenuFolded(!folded),
                icon: AnimatedRotation(
                  turns: folded ? 0.5 : 0,
                  duration: _menuAnimation,
                  curve: Curves.easeInOutCubic,
                  child: const Icon(Icons.menu_open),
                ),
              ),
            ),
      titleSpacing: phone ? 0 : 8,
      shape: Border(bottom: BorderSide(color: theme.dividerTheme.color!)),
      title: Text.rich(
        TextSpan(
          children: [
            if (!phone)
              TextSpan(
                text: 'Web Admin  /  ',
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            TextSpan(text: page.label),
          ],
        ),
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: [
        ThemeSwitch(onToggle: settings.toggleTheme),
        const SizedBox(width: 8),
        if (!phone) ...[
          CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              name[0].toUpperCase(),
              style: TextStyle(
                color: theme.colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge,
            ),
          ),
          const SizedBox(width: 8),
        ],
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: phone
              ? IconButton(
                  tooltip: 'Log out',
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout),
                )
              : TextButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout),
                  label: const Text('Log out'),
                ),
        ),
      ],
    );
    if (phone) {
      return Scaffold(
        drawer: Drawer(
          backgroundColor: _SideMenu.colour(context),
          child: _SideMenu(index: _index, onTap: go),
        ),
        appBar: appBar,
        body: child,
      );
    }
    // The menu runs the full height on the left, the top bar over the
    // page only.
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SideMenu(index: _index, onTap: go, folded: folded),
          Expanded(
            child: Scaffold(appBar: appBar, body: child),
          ),
        ],
      ),
    );
  }
}

/// A sun or moon button that switches between light and dark mode.
class ThemeSwitch extends StatelessWidget {
  const ThemeSwitch({super.key, required this.onToggle, this.color});

  /// Called with the brightness on screen now.
  final ValueChanged<Brightness> onToggle;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return IconButton(
      tooltip: dark ? 'Light mode' : 'Dark mode',
      color: color,
      onPressed: () => onToggle(Theme.of(context).brightness),
      icon: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) => RotationTransition(
          turns: Tween(begin: 0.75, end: 1.0).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: Icon(
          dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          key: ValueKey(dark),
        ),
      ),
    );
  }
}

/// The navy side menu. Folding slides it to [menuFoldedWidth]: the words
/// fade out first, then come back after it opens; folded, each icon shows
/// its page's name on hover.
class _SideMenu extends StatelessWidget {
  const _SideMenu({
    required this.index,
    required this.onTap,
    this.folded = false,
  });
  final int index;
  final ValueChanged<int> onTap;
  final bool folded;

  static Color colour(BuildContext context) =>
      context.isDark ? AppColors.appBarDark : AppColors.primary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget fade(Widget child) => AnimatedOpacity(
      opacity: folded ? 0 : 1,
      duration: _menuAnimation,
      // Out in the first half of the slide, in during the second half.
      curve: folded ? const Interval(0, 0.45) : const Interval(0.5, 1),
      child: child,
    );
    return AnimatedContainer(
      duration: _menuAnimation,
      curve: Curves.easeInOutCubic,
      width: folded ? menuFoldedWidth : menuOpenWidth,
      color: colour(context),
      child: ClipRect(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 20, 12, 26),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 52,
                      child: Center(
                        child: SmartShopLogo(size: 40, shadow: false),
                      ),
                    ),
                    Expanded(
                      child: fade(
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SmartShop',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Web Admin',
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final (i, p) in adminPages.indexed)
                _MenuItem(
                  icon: i == index ? p.selected : p.icon,
                  label: p.label,
                  selected: i == index,
                  folded: folded,
                  fade: fade,
                  onTap: () => onTap(i),
                ),
              const Spacer(),
              fade(
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'UTS Koperasi · University of Technology Sarawak',
                    maxLines: 2,
                    overflow: TextOverflow.clip,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white60,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.folded,
    required this.fade,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final bool folded;
  final Widget Function(Widget) fade;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Semantics(
        container: true,
        button: true,
        selected: selected,
        // Folded, the name shows on hover (and is what screen readers say).
        child: Tooltip(
          message: folded ? label : '',
          preferBelow: false,
          child: Material(
            color: selected
                ? Colors.white.withValues(alpha: 0.16)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              hoverColor: Colors.white.withValues(alpha: 0.08),
              onTap: onTap,
              child: SizedBox(
                height: 48,
                child: Row(
                  children: [
                    SizedBox(width: 52, child: Icon(icon, color: Colors.white)),
                    Expanded(
                      child: fade(
                        Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.clip,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Signed in, but not with an admin account.
class _NotAdmin extends StatelessWidget {
  const _NotAdmin({required this.onLogout});
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyState(
        icon: Icons.admin_panel_settings_outlined,
        title: 'This account is not an admin',
        message:
            'Only admin accounts can use the Web Admin. Students, crew and '
            'the shop owner use the SmartShop app.',
        action: FilledButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout),
          label: const Text('Log out'),
        ),
      ),
    );
  }
}
