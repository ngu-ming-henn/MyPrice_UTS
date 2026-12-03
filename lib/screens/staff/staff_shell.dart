import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../../viewmodels/auth_view_model.dart';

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
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index(tabs),
        onDestinationSelected: (i) => context.go(tabs[i]),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: context.tr('Dashboard'),
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            selectedIcon: Icon(Icons.inventory_2),
            label: context.tr('Stock'),
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: context.tr('Orders'),
          ),
          if (!isCrew)
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: context.tr('Money'),
            ),
          NavigationDestination(
            icon: Icon(Icons.more_horiz),
            label: context.tr('More'),
          ),
          if (isCrew)
            NavigationDestination(
              icon: Icon(Icons.shopping_bag_outlined),
              label: context.tr('Shop'),
            ),
        ],
      ),
    );
  }
}
