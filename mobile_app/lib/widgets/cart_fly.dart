import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../models/product.dart';
import 'product_widgets.dart';

/// A cart icon on screen that items can fly into (see CartButton).
abstract class CartTarget {
  /// The cart icon's middle, in screen coordinates.
  Offset? get center;

  /// Bounces the icon when something lands in it.
  void bump();
}

/// Cart icons register here while they are on screen.
class CartTargets {
  CartTargets._();
  static final _all = <CartTarget>[];

  static void add(CartTarget t) => _all.add(t);
  static void remove(CartTarget t) => _all.remove(t);

  /// The newest cart icon that has a place on screen.
  static CartTarget? get visible {
    for (final t in _all.reversed) {
      if (t.center != null) return t;
    }
    return null;
  }
}

/// The product's photo flies in an arc from [from] (the button tapped) into
/// the cart icon, which bounces when it lands. TalkBack hears "[message]".
void flyToCart(BuildContext from, Product product, {required String message}) {
  final view = View.of(from);
  SemanticsService.sendAnnouncement(
    view,
    message,
    Directionality.of(from),
  ).ignore();

  final target = CartTargets.visible;
  final overlay = Overlay.maybeOf(from, rootOverlay: true);
  final box = from.findRenderObject();
  final end = target?.center;
  if (target == null ||
      end == null ||
      overlay == null ||
      box is! RenderBox ||
      !box.attached ||
      MediaQuery.disableAnimationsOf(from)) {
    target?.bump();
    return;
  }
  final start = box.localToGlobal(box.size.center(Offset.zero));
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Flight(
      start: start,
      end: end,
      product: product,
      onLanded: () {
        entry.remove();
        target.bump();
      },
    ),
  );
  overlay.insert(entry);
}

class _Flight extends StatefulWidget {
  const _Flight({
    required this.start,
    required this.end,
    required this.product,
    required this.onLanded,
  });

  final Offset start;
  final Offset end;
  final Product product;
  final VoidCallback onLanded;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward().whenComplete(widget.onLanded);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.start;
    final b = widget.end;
    // Up over the screen and down into the cart (a quadratic curve).
    final top = (a.dy < b.dy ? a.dy : b.dy) - 140;
    final control = Offset((a.dx + b.dx) / 2, top);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = Curves.easeInOutCubic.transform(_controller.value);
          final u = 1 - t;
          final p = a * (u * u) + control * (2 * u * t) + b * (t * t);
          final size = lerpDouble(58, 18, t)!;
          return Stack(
            children: [
              Positioned(
                left: p.dx - size / 2,
                top: p.dy - size / 2,
                width: size,
                height: size,
                child: Opacity(opacity: lerpDouble(1, 0.55, t)!, child: child),
              ),
            ],
          );
        },
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surface,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF262476).withValues(alpha: 0.28),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipOval(
            child: FittedBox(
              child: ProductImage(product: widget.product, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}
