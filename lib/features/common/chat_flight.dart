import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Where a bubble comes from: the thing on screen it grows out of.
class Launch {
  const Launch({
    required this.box,
    required this.color,
    required this.radius,
    this.inset = Offset.zero,
    this.ink,
    this.textSize,
  });

  /// Measures the widget that owns [key]. Null when it is not on screen.
  static Launch? of(
    GlobalKey key, {
    required Color color,
    required double radius,
    Offset inset = Offset.zero,
    Color? ink,
    double? textSize,
  }) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return Launch(
      box: box.localToGlobal(Offset.zero) & box.size,
      color: color,
      radius: radius,
      inset: inset,
      ink: ink,
      textSize: textSize,
    );
  }

  /// In global coordinates.
  final Rect box;
  final Color color;
  final double radius;

  /// Where its text starts, from its top left corner.
  final Offset inset;

  /// Colour and size of its text. Without [ink] there was no text, so the words
  /// fade in on the way.
  final Color? ink;
  final double? textSize;
}

/// Draws a bubble around its child and moves it to its place: out of the
/// [from] box when there is one, otherwise by dropping in from above.
///
/// The space it needs opens up at the same speed, so the rest of the
/// conversation is pushed up by it.
class BubbleFlight extends SingleChildRenderObjectWidget {
  const BubbleFlight({
    super.key,
    required this.flight,
    required this.mine,
    required this.color,
    required this.radii,
    required this.inset,
    this.gap = 0,
    this.from,
    super.child,
  });

  /// 0 at the start, 1 in place, a little more when it bounces.
  final Animation<double> flight;

  /// Sits on the right.
  final bool mine;
  final Color color;
  final BorderRadius radii;

  /// Space between the bubble and its text.
  final Offset inset;

  /// Space above the bubble.
  final double gap;
  final Launch? from;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFlight(flight, mine, color, radii, inset, gap, from);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderFlight).update(
        mine,
        color,
        radii,
        inset,
        gap,
        from,
      );
}

class _RenderFlight extends RenderShiftedBox {
  _RenderFlight(
    this.flight,
    this._mine,
    this._color,
    this._radii,
    this._inset,
    this._gap,
    this._from,
  ) : super(null);

  final Animation<double> flight;
  bool _mine;
  Color _color;
  BorderRadius _radii;
  Offset _inset;
  double _gap;
  Launch? _from;

  /// How far a bubble falls when nothing launched it.
  static const _drop = 46.0;

  void update(
    bool mine,
    Color color,
    BorderRadius radii,
    Offset inset,
    double gap,
    Launch? from,
  ) {
    if (mine != _mine || gap != _gap) markNeedsLayout();
    if (color != _color || radii != _radii || from != _from) markNeedsPaint();
    _mine = mine;
    _color = color;
    _radii = radii;
    _inset = inset;
    _gap = gap;
    _from = from;
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    flight.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    flight.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    final width = constraints.maxWidth;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(
      BoxConstraints(maxWidth: math.min(width * .8, 440)),
      parentUsesSize: true,
    );
    final full = child.size;
    final height = math.max(0.0, (full.height + _gap) * flight.value);
    size = constraints.constrain(Size(width, height));
    // It stands on the floor of its space, which never moves.
    (child.parentData! as BoxParentData).offset = Offset(
      _mine ? width - full.width : 0,
      height - full.height,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final v = flight.value;
    final at = offset + (child.parentData! as BoxParentData).offset;
    final own = at & child.size;
    var box = own;
    var shift = Offset.zero;
    var color = _color;
    var radii = _radii;
    if (v != 1) {
      if (_from case final from?) {
        final start =
            (globalToLocal(from.box.topLeft) + offset) & from.box.size;
        final words = start.topLeft + from.inset - (own.topLeft + _inset);
        box = Rect.fromLTRB(
          lerpDouble(start.left, own.left, v)!,
          lerpDouble(start.top, own.top, v)!,
          lerpDouble(start.right, own.right, v)!,
          lerpDouble(start.bottom, own.bottom, v)!,
        );
        shift = words * (1 - v);
        color = Color.lerp(from.color, _color, (v * 3).clamp(0, 1))!;
        radii = BorderRadius.lerp(
          BorderRadius.circular(from.radius),
          _radii,
          v.clamp(0, 1),
        )!;
      } else {
        shift = Offset(0, -_drop * (1 - v));
        box = own.shift(shift);
        color = _color.withValues(alpha: _color.a * (v * 2).clamp(0, 1));
      }
    }
    final shape = radii.toRRect(box);
    context.canvas.drawRRect(shape, Paint()..color = color);
    if (v == 1 || _from == null || _from?.ink != null) {
      context.paintChild(child, at + shift);
      return;
    }
    // The words are wider than the small bubble they grow out of.
    context.pushClipRRect(
      needsCompositing,
      Offset.zero,
      box,
      shape,
      (context, _) => context.paintChild(child, at + shift),
    );
  }
}
