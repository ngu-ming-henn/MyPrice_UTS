import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../l10n/strings.dart';
import '../../viewmodels/auth_view_model.dart';
import '../../widgets/ai_widgets.dart';
import '../../widgets/floating_nav_bar.dart';

/// Student bottom bar: Home · Scan · the AI robot · Orders · Profile; crew
/// (part-time students) also get "Work", which takes them to the staff
/// app.
class StudentShell extends StatelessWidget {
  const StudentShell({super.key, required this.location, required this.child});

  final String location;
  final Widget child;

  static const _tabs = ['/home', '/scan', '/orders', '/profile', '/staff'];

  @override
  Widget build(BuildContext context) {
    final isCrew = context.select<AuthViewModel, bool>((a) => a.isCrew);
    final index = _tabs.indexWhere(location.startsWith);
    return Scaffold(
      // The page runs behind the floating glass bar.
      extendBody: true,
      body: child,
      bottomNavigationBar: FloatingNavBar(
        index: index < 0 ? 0 : index,
        onTap: (i) => context.go(_tabs[i]),
        // The AI robot in the middle: always one tap away.
        center: AiNavButton(onTap: () => context.push('/assistant?listen=1')),
        centerLabel: context.tr('Ask AI'),
        items: [
          NavItem(
            Icons.home_outlined,
            context.tr('Home'),
            selectedIcon: Icons.home_rounded,
          ),
          NavItem(Icons.qr_code_scanner, context.tr('Scan')),
          NavItem(
            Icons.receipt_long_outlined,
            context.tr('Orders'),
            selectedIcon: Icons.receipt_long,
          ),
          NavItem(
            Icons.person_outline,
            context.tr('Profile'),
            selectedIcon: Icons.person,
          ),
          if (isCrew) NavItem(Icons.badge_outlined, context.tr('Work')),
        ],
      ),
    );
  }
}
