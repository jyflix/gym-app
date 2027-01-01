import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Where something takes off: a point on the screen and its size there, as a
/// multiple of its size at home.
typedef Takeoff = ({Offset at, double scale});

/// Lets its child arrive from another place on the screen, as a card that lifts
/// off, falls into its own place with weight and becomes part of the page.
///
/// The child keeps its place in the layout while it is in the air.
class Flight extends StatefulWidget {
  const Flight({
    super.key,
    required this.from,
    required this.anchor,
    required this.child,
    this.hold = Duration.zero,
    this.onLand,
  });

  final Takeoff from;

  /// The point of the child that starts at [from].
  final Offset anchor;

  /// Time in the air before it drops.
  final Duration hold;

  /// Runs at the moment of contact.
  final VoidCallback? onLand;
  final Widget child;

  @override
  State<Flight> createState() => _FlightState();
}

class _FlightState extends State<Flight> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  )..addListener(_watch);
  Timer? _wait;
  bool _landed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_wait != null || _landed) return;
    if (Motion.reduced(context)) {
      _landed = true;
      _c.value = 1;
      return;
    }
    _wait = Timer(widget.hold, () {
      if (mounted) _c.springTo(1, mass: Mass.kg25);
    });
  }

  void _watch() {
    if (_landed || _c.value < 1) return;
    _landed = true;
    Haptics.fire(Haptic.heavy);
    widget.onLand?.call();
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FlightPath(
    flight: _c,
    from: widget.from,
    anchor: widget.anchor,
    ground: context.k.raised,
    child: widget.child,
  );
}

class _FlightPath extends SingleChildRenderObjectWidget {
  const _FlightPath({
    required this.flight,
    required this.from,
    required this.anchor,
    required this.ground,
    super.child,
  });

  final Animation<double> flight;
  final Takeoff from;
  final Offset anchor;
  final Color ground;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlight(flight, from, anchor, ground);

  @override
  void updateRenderObject(BuildContext context, _RenderFlight renderObject) {
    renderObject
      ..from = from
      ..anchor = anchor
      ..ground = ground;
  }
}

/// Works out the distance to fly while painting, so it stays right when the
/// page scrolls or other rows move at the same time.
class _RenderFlight extends RenderProxyBox {
  _RenderFlight(this.flight, this.from, this.anchor, this.ground);

  final Animation<double> flight;
  Takeoff from;
  Offset anchor;
  Color ground;

  /// It touched its place once. From then on it is part of the page, also while
  /// it still bounces.
  bool _down = false;

  /// So close to home, in pixels, the card starts to melt into the page.
  static const _near = 26.0;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    flight.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    flight.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final v = flight.value;
    if (v == 1) {
      layer = null;
      return super.paint(context, offset);
    }
    _down |= v > 1;
    final home = localToGlobal(anchor);
    // It bounces up and down where it lands, never sideways.
    final across = v.clamp(0.0, 1.0);
    final away = Offset(
      (from.at.dx - home.dx) * (1 - across),
      (from.at.dy - home.dy) * (1 - v) - math.sin(across * math.pi) * 18,
    );
    final scale = from.scale + (1 - from.scale) * across;
    layer = context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.identity()
        ..translateByDouble(away.dx + anchor.dx, away.dy + anchor.dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1)
        ..translateByDouble(-anchor.dx, -anchor.dy, 0, 1),
      (context, offset) {
        if (!_down) {
          final solid = (away.distance / _near).clamp(0.0, 1.0);
          _paintCard(context.canvas, offset, solid);
        }
        super.paint(context, offset);
      },
      oldLayer: layer as TransformLayer?,
    );
  }

  /// The card under the child while it is off the ground.
  void _paintCard(Canvas canvas, Offset offset, double alpha) {
    final card = RRect.fromRectAndRadius(
      Rect.fromLTRB(-8, -2, size.width + 8, size.height + 2).shift(offset),
      const Radius.circular(Corner.card),
    );
    canvas
      ..drawRRect(
        card.shift(const Offset(0, 10)),
        Paint()
          ..color = Colors.black.withValues(alpha: .22 * alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      )
      ..drawRRect(card, Paint()..color = ground.withValues(alpha: alpha));
  }
}
