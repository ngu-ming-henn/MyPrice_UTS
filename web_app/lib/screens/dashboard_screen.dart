import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/widgets/common.dart';

import '../viewmodels/admin_dashboard_view_model.dart';
import '../viewmodels/admin_users_view_model.dart' show activeDays;
import '../widgets/admin_charts.dart';
import '../widgets/admin_widgets.dart';

/// Web Admin Dashboard: the accounts and today's shop at a glance
/// ([AdminDashboardViewModel]).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminDashboardViewModel>();
    if (vm.error != null) return ErrorView(error: vm.error!);
    if (vm.loading) return const LoadingView();
    final signUps = vm.signUps;
    return PageBody(
      children: [
        PageHeader(
          title: 'Dashboard',
          subtitle: 'Live from SmartShop · ${formatDate(vm.now)}',
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('/users'),
              icon: const Icon(Icons.people_outline),
              label: const Text('Manage users'),
            ),
            FilledButton.icon(
              onPressed: () => context.go('/analytics'),
              icon: const Icon(Icons.insights),
              label: const Text('Open analytics'),
            ),
          ],
        ),
        CardGrid(
          maxColumns: 4,
          children: [
            KpiCard(
              label: 'Total users',
              value: '${vm.totalUsers}',
              icon: Icons.people_alt_outlined,
              color: context.brand,
              note:
                  '${vm.count(UserRoles.student)} students · '
                  '${vm.staffCount} staff',
            ),
            KpiCard(
              label: 'Active users ($activeDays days)',
              value: '${vm.activeUsers}',
              icon: Icons.bolt_outlined,
              color: AppColors.eco,
              note: '${vm.activePct}% of all accounts',
            ),
            KpiCard(
              label: 'New this week',
              value: '${vm.newThisWeek}',
              icon: Icons.person_add_alt_1_outlined,
              color: const Color(0xFF6A1B9A),
              note: 'accounts created in 7 days',
              trend: [
                for (final d in signUps.skip(signUps.length - 7)) d.count,
              ],
            ),
            KpiCard(
              label: "Today's sales",
              value: formatRM(vm.salesTodaySen),
              icon: Icons.payments_outlined,
              color: const Color(0xFFB26A00),
              note: '${vm.ordersToday} orders · ${vm.waiting} waiting',
              trend: vm.salesWeek,
            ),
          ],
        ),
        const SizedBox(height: 14),
        PanelRow(
          flex: const [3, 2],
          children: [
            Panel(
              title: 'New accounts per day',
              subtitle: 'Last ${AdminDashboardViewModel.days} days',
              grow: true,
              child: ColumnChart(
                values: [for (final d in signUps) d.count],
                labelOf: (i) => dateFormat('d/M').format(signUps[i].day),
                labelEvery: 5,
                tooltipOf: (i) =>
                    '${signUps[i].count} new · '
                    '${dateFormat('EEE, d MMM').format(signUps[i].day)}',
                color: const Color(0xFF6A1B9A),
              ),
            ),
            Panel(
              title: 'Users by role',
              subtitle: 'Every account in SmartShop',
              center: true,
              child: DonutChart(
                centerLabel: 'Users',
                format: (v) => '$v',
                slices: [
                  ('Students', vm.count(UserRoles.student), chartPalette[1]),
                  ('Crew', vm.count(UserRoles.crew), chartPalette[3]),
                  ('Owners', vm.count(UserRoles.staff), chartPalette[0]),
                  ('Admins', vm.count(UserRoles.admin), chartPalette[4]),
                ].where((s) => s.$2 > 0).toList(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        PanelRow(
          flex: const [2, 3],
          children: [
            Panel(
              title: 'Last opened the app',
              subtitle: 'Active = opened in the last $activeDays days',
              center: true,
              child: BarList(
                items: vm.lastSeenGroups,
                format: (v) => '$v',
                trailing: (i) => i < 2 ? 'active' : 'inactive',
                colors: const [
                  AppColors.eco,
                  Color(0xFF43A047),
                  Color(0xFFB26A00),
                  Color(0xFF90A4AE),
                ],
              ),
            ),
            Panel(
              title: 'Newest accounts',
              trailing: TextButton(
                onPressed: () => context.go('/users'),
                child: const Text('See all'),
              ),
              child: Column(
                children: [
                  for (final u in vm.recentUsers)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      leading: CircleAvatar(
                        radius: 18,
                        backgroundColor: context.colors.primaryContainer,
                        child: Text(
                          u.name.isEmpty ? '?' : u.name[0].toUpperCase(),
                        ),
                      ),
                      title: Text(u.name.isEmpty ? u.email : u.name),
                      subtitle: Text(u.email),
                      trailing: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          RoleTag(role: u.role),
                          Text(
                            formatDate(u.createdAt!),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
