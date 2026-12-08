import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../../l10n/strings.dart';
import '../../widgets/brand.dart';
import '../../widgets/motion.dart';

/// About the app. Language, light / dark mode and notifications are on
/// the Profile screen.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('About SmartShop'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FadeSlideIn(
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const SmartShopLogo(size: 36, shadow: false),
                        const SizedBox(width: 10),
                        Text(
                          context.tr('About SmartShop'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'A mobile pre-order and QR code pickup app for UTS '
                        'Koperasi. Check live price and stock, pre-order to '
                        'skip the queue, collect with a QR code, and save '
                        'paper and plastic with digital receipts.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Supports SDG 11 — Sustainable Cities and Communities.',
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Near expiry: within {days} days · {points} points = RM1',
                        {
                          'days': AppRules.nearExpiryDays,
                          'points': AppRules.pointsPerRinggitVoucher,
                        },
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr(
                        'Team Sustainable Smart Campus · Version {version}',
                        {'version': '1.0.0'},
                      ),
                      style: theme.textTheme.bodySmall,
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const UtsCrest(size: 36),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Built for UTS Koperasi, University of '
                              'Technology Sarawak',
                            ),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // The campus photos are free to use with this credit (licence).
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Photo credits'),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '• ${context.tr('UTS campus, Sibu: Cerevisae')}\n'
                      '• ${context.tr('Nasi lemak on banana leaf: Jpatokal')}\n'
                      '• ${context.tr('Nasi lemak with coconut: {author}', {'author': 'مانفی'})}\n'
                      '• ${context.tr('Reusable shopping bag: TooHotToHandle (CC BY-SA 3.0)')}\n'
                      '• ${context.tr('Sample product photos: Open Food Facts contributors (CC BY-SA 3.0) and Wikimedia Commons authors, background removed.')}\n'
                      '${context.tr('All from Wikimedia Commons, licence CC BY-SA 4.0 unless shown (creativecommons.org/licenses).')}',
                      style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
