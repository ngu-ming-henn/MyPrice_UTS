import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/widgets/common.dart';

import '../viewmodels/admin_users_view_model.dart';
import '../widgets/admin_widgets.dart';

/// Web Admin Users: every account, filtered by role or "active", with a
/// password-reset email and role changes ([AdminUsersViewModel]).
class UsersScreen extends StatelessWidget {
  const UsersScreen({super.key});

  Future<void> _changeRole(
    BuildContext context,
    AppUser user,
    String role,
  ) async {
    if (role == user.role) return;
    final vm = context.read<AdminUsersViewModel>();
    final ok = await confirm(
      context,
      title: 'Make ${user.name} ${roleLabel(role).toLowerCase()}?',
      message: switch (role) {
        UserRoles.staff =>
          'Owners manage the whole shop in the app: products, prices, money '
              'and the team.',
        UserRoles.crew =>
          'Crew work at the counter in the app: orders, counter sales and '
              'stock, but no prices or money.',
        _ =>
          'They go back to a normal student account. Their orders, points '
              'and wallet stay.',
      },
      confirmLabel: 'Change role',
      cancelLabel: 'Cancel',
    );
    if (!ok || !context.mounted) return;
    try {
      await vm.setRole(user, role);
      if (context.mounted) {
        showSnack(
          context,
          '${user.name} is now ${roleLabel(role).toLowerCase()}.',
        );
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _resetPassword(BuildContext context, AppUser user) async {
    final vm = context.read<AdminUsersViewModel>();
    final ok = await confirm(
      context,
      title: 'Send a password reset email?',
      message:
          'Firebase emails ${user.email} a link to choose a new password. '
          'Their current password keeps working until they change it.',
      confirmLabel: 'Send email',
      cancelLabel: 'Cancel',
    );
    if (!ok || !context.mounted) return;
    try {
      await vm.sendPasswordReset(user);
      if (context.mounted) {
        showSnack(context, 'Password reset email sent to ${user.email}.');
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<AdminUsersViewModel>();
    if (vm.error != null) return ErrorView(error: vm.error!);
    if (vm.loading) return const LoadingView();
    final users = vm.users;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeader(
          title: 'Users',
          subtitle:
              '${vm.count(null)} accounts · ${vm.activeCount} active in the '
              'last $activeDays days',
          actions: [
            SearchBox(
              hint: 'Search name, email or student ID',
              onChanged: vm.search,
            ),
          ],
        ),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilterBar<String>(
              options: [
                (null, 'All', vm.count(null)),
                (UserRoles.student, 'Students', vm.count(UserRoles.student)),
                (UserRoles.crew, 'Crew', vm.count(UserRoles.crew)),
                (UserRoles.staff, 'Owners', vm.count(UserRoles.staff)),
                (UserRoles.admin, 'Admins', vm.count(UserRoles.admin)),
              ],
              selected: vm.role,
              onSelected: vm.filter,
            ),
            FilterChip(
              avatar: Icon(Icons.bolt, size: 18, color: context.eco),
              label: Text('Active only  ${vm.activeCount}'),
              selected: vm.activeOnly,
              onSelected: vm.setActiveOnly,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          clipBehavior: Clip.antiAlias,
          child: users.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(32),
                  child: EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'No users match',
                  ),
                )
              : LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: box.maxWidth),
                      child: DataTable(
                        headingRowColor: WidgetStatePropertyAll(
                          context.colors.primaryContainer.withValues(
                            alpha: 0.5,
                          ),
                        ),
                        columnSpacing: 28,
                        horizontalMargin: 20,
                        dataRowMinHeight: 60,
                        dataRowMaxHeight: 68,
                        columns: const [
                          DataColumn(label: Text('User')),
                          DataColumn(label: Text('Student ID')),
                          DataColumn(label: Text('Role')),
                          DataColumn(label: Text('Status')),
                          DataColumn(label: Text('Points'), numeric: true),
                          DataColumn(label: Text('Wallet'), numeric: true),
                          DataColumn(label: Text('Joined')),
                          DataColumn(label: Text('Actions')),
                        ],
                        rows: [
                          for (final u in users)
                            DataRow(
                              cells: [
                                DataCell(_UserCell(user: u, me: vm.isMe(u))),
                                DataCell(
                                  Text(u.studentId.isEmpty ? '–' : u.studentId),
                                ),
                                DataCell(RoleTag(role: u.role)),
                                DataCell(_StatusCell(user: u, now: vm.now)),
                                DataCell(Text('${u.greenPoints}')),
                                DataCell(Text(formatRM(u.walletSen))),
                                DataCell(
                                  Text(
                                    u.createdAt == null
                                        ? '–'
                                        : formatDate(u.createdAt!),
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Send password reset email',
                                        onPressed: vm.busy
                                            ? null
                                            : () => _resetPassword(context, u),
                                        icon: const Icon(Icons.lock_reset),
                                      ),
                                      PopupMenuButton<String>(
                                        tooltip: vm.canChangeRole(u)
                                            ? 'Change role'
                                            : 'This role is changed in the '
                                                  'Firebase console',
                                        enabled:
                                            vm.canChangeRole(u) && !vm.busy,
                                        icon: const Icon(
                                          Icons.manage_accounts_outlined,
                                        ),
                                        onSelected: (r) =>
                                            _changeRole(context, u, r),
                                        itemBuilder: (_) => [
                                          for (final r in const [
                                            UserRoles.student,
                                            UserRoles.crew,
                                            UserRoles.staff,
                                          ])
                                            CheckedPopupMenuItem(
                                              value: r,
                                              checked: u.role == r,
                                              child: Text(roleLabel(r)),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 12),
        Text(
          'Admins are given in the Firebase console (users → role: admin). '
          'Password resets are sent by Firebase Authentication; the admin '
          'never sees anyone\'s password.',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _UserCell extends StatelessWidget {
  const _UserCell({required this.user, required this.me});
  final AppUser user;
  final bool me;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: context.colors.primaryContainer,
          backgroundImage: user.photo == null ? null : MemoryImage(user.photo!),
          child: user.photo == null
              ? Text(user.name.isEmpty ? '?' : user.name[0].toUpperCase())
              : null,
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              me ? '${user.name} (you)' : user.name,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(user.email, style: theme.textTheme.bodySmall),
          ],
        ),
      ],
    );
  }
}

class _StatusCell extends StatelessWidget {
  const _StatusCell({required this.user, required this.now});
  final AppUser user;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final seen = user.lastSeenAt;
    final active = isActive(user, now);
    final colour = active ? context.eco : Theme.of(context).colorScheme.outline;
    final days = seen == null ? null : now.difference(seen).inDays;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 10, color: colour),
        const SizedBox(width: 6),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              active ? 'Active' : 'Inactive',
              style: TextStyle(color: colour, fontWeight: FontWeight.w700),
            ),
            Text(
              seen == null
                  ? 'not seen yet'
                  : days == 0
                  ? 'today, ${formatTime(seen)}'
                  : days == 1
                  ? 'yesterday'
                  : '$days days ago',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }
}
