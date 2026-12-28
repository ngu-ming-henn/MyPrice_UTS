import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme.dart';
import '../core/utils/whatsapp.dart';
import '../l10n/strings.dart';
import '../models/app_user.dart';
import 'common.dart';
import 'user_avatar.dart';

/// Sends a list on WhatsApp. The owner picks one of the [team] (their chat
/// opens with the message, [message] greets them by name) or "someone
/// else" (WhatsApp asks which contact, e.g. the supplier). Someone without
/// a number gets one typed in first, saved to their profile with
/// [savePhone] for next time. Without WhatsApp the message is copied.
Future<void> sendOnWhatsApp(
  BuildContext context, {
  required String title,
  required List<AppUser> team,
  required Future<void> Function(AppUser member, String phone) savePhone,
  required String Function(AppUser? to) message,
  String? otherHint,
}) async {
  final picked = await showModalBottomSheet<_Pick>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _SendSheet(title: title, team: team, otherHint: otherHint),
  );
  if (picked == null || !context.mounted) return;
  final to = picked.member;
  var phone = to == null ? null : whatsAppNumber(to.phone);
  if (to != null && phone == null) {
    final typed = await _askPhone(context, to);
    if (typed == null || !context.mounted) return;
    phone = whatsAppNumber(typed);
    try {
      await savePhone(to, typed);
    } catch (e) {
      // Still send this time; the number just is not saved.
      if (context.mounted) showError(context, e);
    }
  }
  final text = message(to);
  var opened = false;
  try {
    opened = await launchUrl(
      whatsAppLink(text, phone: phone),
      mode: LaunchMode.externalApplication,
    );
  } on Exception {
    // No app for the link: copy the message instead.
    opened = false;
  }
  if (!opened && context.mounted) {
    await Clipboard.setData(ClipboardData(text: text));
    if (context.mounted) {
      showSnack(
        context,
        context.tr('WhatsApp did not open. The list is copied.'),
      );
    }
  }
}

/// Who was picked: one of the team, or someone else (null).
typedef _Pick = ({AppUser? member});

class _SendSheet extends StatelessWidget {
  const _SendSheet({required this.title, required this.team, this.otherHint});
  final String title;
  final List<AppUser> team;
  final String? otherHint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    context.tr(
                      'Pick who gets it: WhatsApp opens their chat with the '
                      'list ready.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (team.isEmpty)
              ListTile(
                leading: Icon(Icons.info_outline, color: context.brand),
                title: Text(context.tr('No crew yet')),
                subtitle: Text(context.tr('Add them in More → Team.')),
              ),
            for (final m in team)
              ListTile(
                leading: UserAvatar(name: m.name, photo: m.photo, radius: 20),
                title: Text(
                  m.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${context.tr(m.isCrew ? 'Crew' : 'Owner')} · '
                  '${m.phone.trim().isEmpty ? context.tr('No WhatsApp number yet: tap to add') : m.phone.trim()}',
                ),
                trailing: Icon(
                  m.phone.trim().isEmpty ? Icons.add_call : Icons.send,
                  color: context.brand,
                ),
                onTap: () => Navigator.pop(context, (member: m)),
              ),
            const Divider(),
            ListTile(
              leading: CircleAvatar(
                radius: 20,
                backgroundColor: context.colors.secondaryContainer,
                child: Icon(Icons.person_search, color: context.brand),
              ),
              title: Text(
                context.tr('Someone else'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                otherHint ?? context.tr('WhatsApp asks which contact'),
              ),
              trailing: Icon(Icons.chevron_right, color: context.brand),
              onTap: () => Navigator.pop(context, (member: null)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for [member]'s WhatsApp number; null when cancelled.
Future<String?> _askPhone(BuildContext context, AppUser member) {
  final controller = TextEditingController();
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(
        context.tr('WhatsApp number of {name}', {'name': member.firstName}),
      ),
      content: Form(
        key: form,
        child: TextFormField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            hintText: '012-345 6789',
            prefixIcon: const Icon(Icons.phone_outlined),
            helperText: context.tr('Saved in their profile for next time'),
          ),
          validator: (v) => whatsAppNumber(v ?? '') == null
              ? context.tr('Enter a valid phone number, e.g. 012-345 6789')
              : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 44)),
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(ctx, controller.text.trim());
            }
          },
          child: Text(context.tr('Save and send')),
        ),
      ],
    ),
  );
}
