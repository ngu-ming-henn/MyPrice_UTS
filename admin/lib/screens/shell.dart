import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/viewmodels/auth_view_model.dart';
import 'package:smartshop/widgets/brand.dart';
import 'package:smartshop/widgets/common.dart';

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

/// Every page of the Web Admin: a side menu (a drawer on a narrow window),
/// a top bar with the admin's name and Log out, and the page.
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
    final user = auth.user;
    if (auth.status != AuthStatus.signedIn) {
      return const Scaffold(body: LoadingView());
    }
    if (user == null || !user.isAdmin) {
      return _NotAdmin(onLogout: () => context.read<AuthViewModel>().signOut());
    }
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final theme = Theme.of(context);
    final page = adminPages[_index];
    final menu = _SideMenu(
      index: _index,
      onTap: (i) {
        if (!wide) Navigator.of(context).maybePop();
        context.go(adminPages[i].path);
      },
    );
    final appBar = AppBar(
      automaticallyImplyLeading: !wide,
      titleSpacing: wide ? 24 : 0,
      title: Text(page.label),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Center(
            child: Text(
              user.name.isEmpty ? user.email : user.name,
              style: theme.textTheme.labelLarge,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextButton.icon(
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
            label: const Text('Log out'),
          ),
        ),
      ],
    );
    // Wide: the menu runs the full height on the left, the top bar over
    // the page only. Narrow: the menu is a drawer.
    if (!wide) {
      return Scaffold(
        drawer: Drawer(child: menu),
        appBar: appBar,
        body: child,
      );
    }
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: 240, child: menu),
          Expanded(
            child: Scaffold(appBar: appBar, body: child),
          ),
        ],
      ),
    );
  }
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.index, required this.onTap});
  final int index;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: context.isDark ? AppColors.appBarDark : AppColors.primary,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
              child: Row(
                children: [
                  const SmartShopLogo(size: 40, shadow: false),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SmartShop',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Web Admin',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            for (final (i, p) in adminPages.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 3,
                ),
                child: Material(
                  color: i == index
                      ? Colors.white.withValues(alpha: 0.16)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    selected: i == index,
                    leading: Icon(
                      i == index ? p.selected : p.icon,
                      color: Colors.white,
                    ),
                    title: Text(
                      p.label,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: i == index
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                    onTap: () => onTap(i),
                  ),
                ),
              ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'UTS Koperasi · University of Technology Sarawak',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white60,
                ),
              ),
            ),
          ],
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
