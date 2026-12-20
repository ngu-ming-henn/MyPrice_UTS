import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/widgets/cutout_image.dart';
import 'package:smartshop/widgets/money_charts.dart';

/// A page's content in a scrolling list. On a big screen it gets wider
/// margins and stops growing at [maxWidth], so the charts stay easy to read.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children, this.maxWidth = 1600});

  final List<Widget> children;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final pad = box.maxWidth >= 1100
            ? 32.0
            : box.maxWidth >= 600
            ? 24.0
            : 16.0;
        final side = math.max(pad, (box.maxWidth - maxWidth) / 2);
        return ListView(
          padding: EdgeInsets.fromLTRB(side, pad, side, pad),
          children: children,
        );
      },
    );
  }
}

/// The title of a page, a line under it, and its buttons on the right.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          Wrap(spacing: 10, runSpacing: 8, children: actions),
        ],
      ),
    );
  }
}

/// Cards in rows: as many columns as fit [minWidth], shared evenly between
/// the rows (6 cards that fit 5 a row make two rows of 3, not 5 and 1),
/// each row as tall as its tallest card.
class CardGrid extends StatelessWidget {
  const CardGrid({
    super.key,
    required this.children,
    this.minWidth = 220,
    this.maxColumns = 6,
    this.gap = 14,
  });

  final List<Widget> children;
  final double minWidth;
  final int maxColumns;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final fit = (box.maxWidth / minWidth).floor().clamp(1, maxColumns);
        final rows = (children.length / fit).ceil();
        final columns = (children.length / rows).ceil();
        return Column(
          children: [
            for (var r = 0; r < children.length; r += columns)
              Padding(
                padding: EdgeInsets.only(top: r == 0 ? 0 : gap),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = r; i < r + columns; i++) ...[
                        if (i > r) SizedBox(width: gap),
                        Expanded(
                          child: i < children.length
                              ? children[i]
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Two or three panels side by side on a wide screen ([flex] sets their
/// share), all as tall as the tallest; one under the other on a narrow one.
class PanelRow extends StatelessWidget {
  const PanelRow({
    super.key,
    required this.children,
    this.flex,
    this.breakpoint = 900,
  });

  final List<Widget> children;
  final List<int>? flex;
  final double breakpoint;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < breakpoint) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, c) in children.indexed) ...[
                if (i > 0) const SizedBox(height: 14),
                c,
              ],
            ],
          );
        }
        return _EqualHeightRow(
          flex: [for (var i = 0; i < children.length; i++) flex?[i] ?? 1],
          gap: 14,
          children: children,
        );
      },
    );
  }
}

/// A row whose children all get the tallest one's height. Each is laid out
/// at its own height first, then again at the tallest. (IntrinsicHeight
/// can't measure the charts: they size themselves with LayoutBuilder.)
class _EqualHeightRow extends MultiChildRenderObjectWidget {
  const _EqualHeightRow({
    required this.flex,
    required this.gap,
    required super.children,
  });

  final List<int> flex;
  final double gap;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualHeightRow(flex, gap);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEqualHeightRow renderObject,
  ) {
    renderObject
      ..flex = flex
      ..gap = gap;
  }
}

class _RowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualHeightRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowParentData> {
  _RenderEqualHeightRow(this._flex, this._gap);

  List<int> _flex;
  set flex(List<int> value) {
    if (listEquals(value, _flex)) return;
    _flex = value;
    markNeedsLayout();
  }

  double _gap;
  set gap(double value) {
    if (value == _gap) return;
    _gap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowParentData) {
      child.parentData = _RowParentData();
    }
  }

  @override
  void performLayout() {
    final children = getChildrenAsList();
    final width = constraints.maxWidth;
    final total = _flex.fold(0, (s, f) => s + f);
    final free = math.max(0.0, width - _gap * (children.length - 1));
    final widths = [for (final f in _flex) free * f / total];
    var tallest = 0.0;
    for (final (i, child) in children.indexed) {
      child.layout(
        BoxConstraints.tightFor(width: widths[i]),
        parentUsesSize: true,
      );
      tallest = math.max(tallest, child.size.height);
    }
    var x = 0.0;
    for (final (i, child) in children.indexed) {
      child.layout(
        BoxConstraints.tightFor(width: widths[i], height: tallest),
        parentUsesSize: true,
      );
      (child.parentData! as _RowParentData).offset = Offset(x, 0);
      x += widths[i] + _gap;
    }
    size = constraints.constrain(Size(width, tallest));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A KPI tile: the label, a big value, the change against the previous
/// period (green up, red down) and a small trend line.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.changePct,
    this.note,
    this.trend,
    this.lowerIsBetter = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final int? changePct;
  final String? note;
  final List<int>? trend;
  final bool lowerIsBetter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final change = changePct;
    final good = change == null || change == 0
        ? null
        : (change > 0) != lowerIsBetter;
    final changeColor = good == null
        ? theme.colorScheme.onSurfaceVariant
        : good
        ? context.eco
        : AppColors.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: color, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text.rich(
              TextSpan(
                children: [
                  if (change != null) ...[
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: Icon(
                        change == 0
                            ? Icons.remove
                            : change > 0
                            ? Icons.arrow_upward
                            : Icons.arrow_downward,
                        size: 14,
                        color: changeColor,
                      ),
                    ),
                    TextSpan(
                      text: ' ${change.abs()}%  ',
                      style: TextStyle(
                        color: changeColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  TextSpan(
                    text: change == null
                        ? (note ?? 'no earlier data to compare')
                        : (note ?? 'vs previous period'),
                  ),
                ],
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (trend != null && trend!.length > 1) ...[
              const Spacer(),
              const SizedBox(height: 8),
              Sparkline(values: trend!, height: 34),
            ],
          ],
        ),
      ),
    );
  }
}

/// A small coloured label.
class Tag extends StatelessWidget {
  const Tag({super.key, required this.label, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Admin, owner, crew or student. Dark colours on a light page, light ones
/// on a dark page, so the small words stay easy to read.
class RoleTag extends StatelessWidget {
  const RoleTag({super.key, required this.role});
  final String role;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return switch (role) {
      UserRoles.admin => Tag(
        label: 'Admin',
        color: dark ? const Color(0xFFD7A6F0) : const Color(0xFF6A1B9A),
        icon: Icons.admin_panel_settings_outlined,
      ),
      UserRoles.staff => Tag(
        label: 'Owner',
        color: context.brand,
        icon: Icons.workspace_premium_outlined,
      ),
      UserRoles.crew => Tag(
        label: 'Crew',
        color: context.warning,
        icon: Icons.badge_outlined,
      ),
      // A darker green than the theme's, readable as small text on its tint.
      _ => Tag(
        label: 'Student',
        color: dark ? AppColors.ecoOnDark : const Color(0xFF1B5E20),
        icon: Icons.school_outlined,
      ),
    };
  }
}

String roleLabel(String role) => switch (role) {
  UserRoles.admin => 'Admin',
  UserRoles.staff => 'Owner',
  UserRoles.crew => 'Crew',
  _ => 'Student',
};

/// The product's cut-out photo, or its first letter on a soft tile.
class ProductThumb extends StatelessWidget {
  const ProductThumb({super.key, required this.product, this.size = 40});
  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final thumb = product.thumb;
    final tile = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.primaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: thumb == null
          ? Text(
              product.name.isEmpty ? '?' : product.name[0].toUpperCase(),
              style: TextStyle(
                color: context.colors.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            )
          : Padding(
              padding: const EdgeInsets.all(3),
              child: Image(
                image: CutoutImage(
                  thumb,
                  cacheKey: '${product.barcode}/thumb/${product.photoVersion}',
                ),
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
    );
    return ExcludeSemantics(child: tile);
  }
}

/// A card with a title, for tables and charts.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.center = false,
    this.grow = false,
    required this.child,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// When a taller panel beside it makes this one taller than it needs:
  /// [center] keeps [child] in the middle (a donut, a short list), [grow]
  /// gives it the extra height (a chart that fills its box); else it stays
  /// at the top.
  final bool center;
  final bool grow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        // Min size: a row of panels first measures each one's own height.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 14),
            if (center)
              Flexible(child: Center(child: child))
            else if (grow)
              Flexible(child: child)
            else
              child,
          ],
        ),
      ),
    );
  }
}

/// A row of choice chips with counts, e.g. "All 32 · Students 28 · Crew 3".
class FilterBar<T> extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<(T?, String, int)> options;
  final T? selected;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (value, label, count) in options)
          ChoiceChip(
            label: Text('$label  $count'),
            selected: selected == value,
            onSelected: (_) => onSelected(value),
          ),
      ],
    );
  }
}

/// A search box for the top of a table.
class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 320,
      child: TextField(
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const Icon(Icons.search),
          isDense: true,
        ),
      ),
    );
  }
}
