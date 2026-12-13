import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../l10n/strings.dart';
import '../models/campus_calendar.dart';
import '../viewmodels/settings_view_model.dart';

/// Language (English / Bahasa Melayu), light / dark mode and notifications.
class PreferencesCard extends StatelessWidget {
  const PreferencesCard({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsViewModel>();
    final theme = Theme.of(context);

    Widget label(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: context.brand),
          const SizedBox(width: 8),
          Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            label(Icons.translate, context.tr('Language')),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: AppStrings.english,
                  label: Text('English'),
                ),
                ButtonSegment(
                  value: AppStrings.malay,
                  label: Text('Bahasa Melayu'),
                ),
              ],
              selected: {settings.language},
              onSelectionChanged: (s) => settings.setLanguage(s.first),
            ),
            const SizedBox(height: 16),
            label(Icons.palette_outlined, context.tr('Appearance')),
            _ThemePicker(
              mode: settings.themeMode,
              onChanged: settings.setThemeMode,
            ),
            const SizedBox(height: 8),
            label(Icons.celebration_outlined, context.tr('Festive look')),
            Text(
              context.tr(
                'Auto: the app dresses up for Christmas, Chinese New Year, '
                'Hari Raya, Gawai, Merdeka and Deepavali. Tap one to preview it.',
              ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final (value, text) in [
                  (SettingsViewModel.festiveAuto, context.tr('Auto')),
                  (SettingsViewModel.festiveOff, context.tr('Off')),
                  for (final o in Occasion.values)
                    if (o.isFestival)
                      (o.id, '${o.emoji} ${context.tr(o.label)}'),
                ])
                  ChoiceChip(
                    label: Text(text),
                    selected: settings.festiveMode == value,
                    onSelected: (_) => settings.setFestiveMode(value),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                Icons.notifications_outlined,
                color: context.brand,
              ),
              title: Text(context.tr('Notifications')),
              subtitle: Text(context.tr('Order ready and stock alerts')),
              value: settings.notificationsEnabled,
              onChanged: settings.setNotificationsEnabled,
            ),
          ],
        ),
      ),
    );
  }
}

/// Light and Dark as two small phone previews to tap, and "Use device
/// settings" (follow the phone) under them.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.mode, required this.onChanged});
  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final system = mode == ThemeMode.system;
    // What the app looks like now (the phone's choice when following it).
    final shown = system
        ? (MediaQuery.platformBrightnessOf(context) == Brightness.dark
              ? ThemeMode.dark
              : ThemeMode.light)
        : mode;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Preview(
              dark: false,
              label: context.tr('Light'),
              selected: shown == ThemeMode.light,
              dimmed: system,
              onTap: () => onChanged(ThemeMode.light),
            ),
            const SizedBox(width: 28),
            _Preview(
              dark: true,
              label: context.tr('Dark'),
              selected: shown == ThemeMode.dark,
              dimmed: system,
              onTap: () => onChanged(ThemeMode.dark),
            ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: Icon(Icons.brightness_auto_outlined, color: context.brand),
          title: Text(context.tr('Use device settings')),
          subtitle: Text(
            context.tr('Match the light or dark mode of your phone'),
          ),
          value: system,
          onChanged: (on) => onChanged(on ? ThemeMode.system : shown),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({
    required this.dark,
    required this.label,
    required this.selected,
    required this.dimmed,
    required this.onTap,
  });

  final bool dark;
  final String label;
  final bool selected;

  /// Following the phone: the choice shows, but softer.
  final bool dimmed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final page = dark ? const Color(0xFF0E1022) : const Color(0xFFF5F4FB);
    final card = dark ? const Color(0xFF22243F) : Colors.white;
    final bar = dark ? AppColors.primaryOnDark : AppColors.primary;
    final line = dark ? const Color(0xFF3A3D5C) : const Color(0xFFDCDDEA);
    final ring = selected ? context.brand : context.colors.outlineVariant;
    return Semantics(
      button: true,
      inMutuallyExclusiveGroup: true,
      checked: selected && !dimmed,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Opacity(
            opacity: dimmed ? 0.7 : 1,
            child: Column(
              children: [
                AnimatedScale(
                  scale: selected ? 1.04 : 1,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 76,
                    height: 120,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: page,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ring,
                        width: selected ? 2.5 : 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: AppColors.primary.withValues(alpha: 0.2),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ]
                          : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          height: 14,
                          decoration: BoxDecoration(
                            color: bar,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final h in [22.0, 22.0])
                          Container(
                            height: h,
                            margin: const EdgeInsets.only(bottom: 5),
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(color: line, width: 0.8),
                            ),
                          ),
                        Row(
                          children: [
                            for (final c in const [
                              Color(0xFF1BAF7A),
                              AppColors.accent,
                              Color(0xFF2A78D6),
                            ])
                              Expanded(
                                child: Container(
                                  height: 18,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ring, width: 2),
                  ),
                  padding: const EdgeInsets.all(3),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? context.brand : Colors.transparent,
                    ),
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
