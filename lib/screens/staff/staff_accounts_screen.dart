import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../l10n/strings.dart';
import '../../models/app_user.dart';
import '../../viewmodels/staff/staff_accounts_view_model.dart';
import '../../widgets/common.dart';
import '../../widgets/motion.dart';
import '../../widgets/user_avatar.dart';
import '../auth/login_screen.dart';

/// More -> Team (owners only): add owners and part-time crew by email,
/// change their role, or remove them from the team (they become students
/// again). No Firebase Console needed. Data and actions:
/// [StaffAccountsViewModel].
class StaffAccountsScreen extends StatefulWidget {
  const StaffAccountsScreen({super.key});

  @override
  State<StaffAccountsScreen> createState() => _StaffAccountsScreenState();
}

class _StaffAccountsScreenState extends State<StaffAccountsScreen> {
  StaffAccountsViewModel get _vm => context.read<StaffAccountsViewModel>();

  Future<void> _add() async {
    final form = GlobalKey<FormState>();
    final email = TextEditingController();
    var role = UserRoles.crew;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(context.tr('Add to team')),
          content: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(context.tr('Type their email and choose their role.')),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: email,
                    autofocus: true,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: context.tr('Email'),
                      prefixIcon: const Icon(Icons.alternate_email),
                    ),
                    validator: validateEmail,
                  ),
                  const SizedBox(height: 16),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: UserRoles.crew,
                        icon: const Icon(Icons.badge_outlined),
                        label: Text(context.tr('Crew')),
                      ),
                      ButtonSegment(
                        value: UserRoles.staff,
                        icon: const Icon(Icons.storefront),
                        label: Text(context.tr('Owner')),
                      ),
                    ],
                    selected: {role},
                    onSelectionChanged: (s) =>
                        setDialogState(() => role = s.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr(
                      role == UserRoles.crew
                          ? 'Crew: counter, orders and stock. No prices, profit or team.'
                          : 'Owner: everything, also money and the team.',
                    ),
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(ctx, true);
              },
              child: Text(context.tr('Add')),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final address = email.text.trim().toLowerCase();
    try {
      final changedNow = await _vm.add(address, role: role);
      if (!mounted) return;
      showSnack(
        context,
        changedNow
            ? context.tr(
                role == UserRoles.crew
                    ? '{email} is now crew.'
                    : '{email} is now an owner.',
                {'email': address},
              )
            : context.tr(
                '{email} added. They get the role when they register.',
                {'email': address},
              ),
      );
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _change(AppUser user, String action) async {
    final vm = _vm;
    var ok = true;
    if (action == 'owner') {
      ok = await confirm(
        context,
        title: context.tr('Make {name} an owner?', {'name': user.name}),
        message: context.tr(
          'They will see cost prices and profit, and can change the team.',
        ),
        confirmLabel: context.tr('Make owner'),
        cancelLabel: context.tr('Cancel'),
      );
    } else if (action == 'remove') {
      ok = await confirm(
        context,
        title: context.tr('Remove {name} from the team?', {'name': user.name}),
        message: context.tr(
          'They become a normal student. Their orders and green points stay.',
        ),
        confirmLabel: context.tr('Remove'),
        cancelLabel: context.tr('Keep'),
        destructive: true,
      );
    }
    if (!ok || !mounted) return;
    try {
      await switch (action) {
        'owner' => vm.makeOwner(user),
        'crew' => vm.makeCrew(user),
        _ => vm.removeFromTeam(user),
      };
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _removeInvite(String email) async {
    final ok = await confirm(
      context,
      title: context.tr('Remove {email}?', {'email': email}),
      message: context.tr('They will not join the team.'),
      confirmLabel: context.tr('Remove'),
      cancelLabel: context.tr('Keep'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await _vm.removeInvite(email);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Widget _person(StaffAccountsViewModel vm, AppUser u) => ListTile(
    leading: UserAvatar(name: u.name, photo: u.photo),
    title: Text(u.name),
    subtitle: Text(u.email),
    // Nobody changes their own role, so there is always an owner left.
    trailing: vm.isMe(u)
        ? Pill(label: context.tr('You'), color: context.brand)
        : PopupMenuButton<String>(
            tooltip: context.tr('Change role'),
            onSelected: (action) => _change(u, action),
            itemBuilder: (_) => [
              if (u.isCrew)
                PopupMenuItem(
                  value: 'owner',
                  child: Text(context.tr('Make owner')),
                )
              else
                PopupMenuItem(
                  value: 'crew',
                  child: Text(context.tr('Make crew')),
                ),
              PopupMenuItem(
                value: 'remove',
                child: Text(context.tr('Remove from team')),
              ),
            ],
          ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = context.watch<StaffAccountsViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('Team'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(context.tr('Add to team')),
      ),
      body: Builder(
        builder: (context) {
          if (vm.error != null) return ErrorView(error: vm.error!);
          if (vm.loading) return const LoadingView();
          final owners = vm.owners;
          final crew = vm.crew;
          final waiting = vm.waiting;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              FadeSlideIn(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('How it works'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '1. ${context.tr('Tap "Add to team", type their email and choose Crew or Owner.')}\n'
                          '2. ${context.tr('Already have a SmartShop account? The change is made straight away.')}\n'
                          '3. ${context.tr('No account yet? Crew register as Student, owners as Koperasi staff, with that email.')}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SectionHeader(
                title: context.tr('Owners ({count})', {'count': owners.length}),
              ),
              Card(
                child: Column(
                  children: [for (final u in owners) _person(vm, u)],
                ),
              ),
              SectionHeader(
                title: context.tr('Crew ({count})', {'count': crew.length}),
              ),
              if (crew.isEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.badge_outlined),
                    title: Text(context.tr('No crew yet.')),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [for (final u in crew) _person(vm, u)],
                  ),
                ),
              SectionHeader(
                title: context.tr('Waiting to join ({count})', {
                  'count': waiting.length,
                }),
              ),
              if (waiting.isEmpty)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.hourglass_empty),
                    title: Text(context.tr('Nobody is waiting.')),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (final invite in waiting)
                        ListTile(
                          leading: const Icon(Icons.mail_outline),
                          title: Text(invite.email),
                          subtitle: Text(
                            context.tr(
                              invite.role == UserRoles.crew
                                  ? 'Becomes crew when they register'
                                  : 'Becomes an owner when they register',
                            ),
                          ),
                          trailing: IconButton(
                            tooltip: context.tr('Remove'),
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _removeInvite(invite.email),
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
