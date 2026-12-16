import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// One tab of the [FloatingNavBar].
class NavItem {
  const NavItem(this.icon, this.label, {IconData? selectedIcon})
    : selectedIcon = selectedIcon ?? icon;

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

/// The bottom bar as a floating frosted-glass pill (iOS style): a navy
/// bubble slides to the tab you pick. [center] (the student's AI) sits in
/// the middle slot and stands a little above the bar, with [centerLabel]
/// under it. Put it in `bottomNavigationBar` of a Scaffold with
/// `extendBody: true`, so the page scrolls behind the glass.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    this.center,
    this.centerLabel,
    this.centerSize = 60,
  });

  final List<NavItem> items;
  final int index;
  final ValueChanged<int> onTap;
  final Widget? center;
  final String? centerLabel;
  final double centerSize;

  static const height = 68.0;

  /// How far the middle button stands above the bar.
  static const rise = 28.0;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final radius = BorderRadius.circular(height / 2);
    final hasCenter = center != null;
    final slots = items.length + (hasCenter ? 1 : 0);
    // The middle slot is the AI's; the tabs sit around it.
    final mid = items.length ~/ 2;
    int slotOf(int i) => hasCenter && i >= mid ? i + 1 : i;
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: dark ? 0.4 : 0.16),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              color: dark
                  ? AppColors.surfaceDark.withValues(alpha: 0.82)
                  : Colors.white.withValues(alpha: 0.86),
              borderRadius: radius,
              border: Border.all(
                color: dark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppColors.primary.withValues(alpha: 0.06),
              ),
            ),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: LayoutBuilder(
                builder: (context, box) {
                  final width = box.maxWidth / slots;
                  return Stack(
                    children: [
                      // The bubble behind the picked tab.
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        left: slotOf(index) * width + 5,
                        top: 6,
                        bottom: 6,
                        width: width - 10,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: dark
                                ? AppColors.primaryOnDark
                                : AppColors.primary,
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            if (hasCenter && i == mid)
                              Expanded(
                                child: ExcludeSemantics(
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 9),
                                    child: Align(
                                      alignment: Alignment.bottomCenter,
                                      child: Text(
                                        centerLabel ?? '',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: context.brand,
                                              fontWeight: FontWeight.w800,
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            Expanded(
                              child: _NavButton(
                                item: items[i],
                                selected: i == index,
                                onTap: () {
                                  if (i == index) return;
                                  HapticFeedback.selectionClick();
                                  onTap(i);
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(12, bottom + 4)),
      child: SizedBox(
        height: height + (hasCenter ? rise : 0),
        child: LayoutBuilder(
          builder: (context, box) {
            final slotWidth = box.maxWidth / slots;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: height,
                  child: pill,
                ),
                if (hasCenter)
                  Positioned(
                    top: 0,
                    left: mid * slotWidth + (slotWidth - centerSize) / 2,
                    child: center!,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final color = selected
        ? (dark ? AppColors.backgroundDark : Colors.white)
        : context.colors.onSurfaceVariant;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Icon(
                selected ? item.selectedIcon : item.icon,
                color: color,
                size: 24,
              ),
            ),
            const SizedBox(height: 2),
            // Inside the bubble (5 narrower on each side than the tab, and
            // round at the ends): a long label shrinks a little instead of
            // running out of it, where white text on the white bar vanishes.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: Theme.of(context).textTheme.labelSmall!.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(item.label, maxLines: 1),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Room under a tab page's last item: the floating bar (and the phone's own
/// bottom edge) when the page runs behind it; 0 elsewhere.
extension NavBarRoom on BuildContext {
  double get navBarRoom => MediaQuery.paddingOf(this).bottom;
}
