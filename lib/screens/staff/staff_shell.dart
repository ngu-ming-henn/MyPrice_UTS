import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../widgets/floating_nav_bar.dart';

/// Staff bottom bar: Dashboard · Stock · Orders · Money · More for the
/// owner. Crew have no Money tab; "Shop" takes them to the student app.
class StaffShell extends StatelessWidget {
  const StaffShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _ownerTabs = [
    '/staff',
    '/staff/stock',
    '/staff/orders',
    '/staff/money',
    '/staff/more',
  ];
  static const _crewTabs = [
    '/staff',
    '/staff/stock',
    '/staff/orders',
    '/staff/more',
    '/home',
  ];

  int _index(List<String> tabs) {
    for (var i = tabs.length - 1; i > 0; i--) {
      if (location.startsWith(tabs[i])) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final isCrew = context.select<AuthViewModel, bool>((a) => a.isCrew);
    final tabs = isCrew ? _crewTabs : _ownerTabs;
    return Scaffold(
      // The page runs behind the floating glass bar.
      extendBody: true,
      body: child,
      bottomNavigationBar: FloatingNavBar(
        index: _index(tabs),
        onTap: (i) => context.go(tabs[i]),
        items: [
          // "Home", not "Dashboard": a short label fits the round bubble
          // (the page itself is still called Dashboard).
          NavItem(
            Icons.dashboard_outlined,
            context.tr('Home'),
            selectedIcon: Icons.dashboard,
          ),
          NavItem(
            Icons.inventory_2_outlined,
            context.tr('Stock'),
            selectedIcon: Icons.inventory_2,
          ),
          NavItem(
            Icons.receipt_long_outlined,
            context.tr('Orders'),
            selectedIcon: Icons.receipt_long,
          ),
          if (!isCrew)
            NavItem(
              Icons.account_balance_wallet_outlined,
              context.tr('Money'),
              selectedIcon: Icons.account_balance_wallet,
            ),
          NavItem(Icons.more_horiz, context.tr('More')),
          if (isCrew) NavItem(Icons.shopping_bag_outlined, context.tr('Shop')),
        ],
      ),
    );
  }
}
