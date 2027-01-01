import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The outline of a job tag: a card with two cut corners and a real hole.
///
/// It lies on its side in a list, with the hole on the left, and hangs from the
/// hole once it is picked up. [hang] goes from 0, lying, to 1, hanging.
class TagShape {
  const TagShape(this.hang);

  final double hang;

  /// Width of the coloured end of a lying tag.
  static const end = 42.0;

  /// Where the hole of a hanging tag is, from its top.
  static const holeTop = 25.0;

  static const _lying = 19.0;
  static const _hanging = 30.0;
  static const _cut = .84;

  double get _t => hang.clamp(0, 1);

  Offset holeIn(Size s) => Offset.lerp(
    Offset(end / 2, s.height / 2),
    Offset(s.width / 2, holeTop),
    _t,
  )!;

  double get holeRadius => ui.lerpDouble(6.5, 9, _t)!;

  Path pathIn(Size s) {
    final t = _t;
    final w = s.width;
    final h = s.height;
    const left = Offset(-1, 0);
    const right = Offset(1, 0);
    const up = Offset(0, -1);
    const down = Offset(0, 1);
    final path = Path();

    /// Rounds a corner, or cuts it off straight when [cut] is 1. [back] leads
    /// along the edge we come from, [on] along the next.
    void corner(Offset at, Offset back, Offset on, double size, double cut) {
      final from = at + back * size;
      final to = at + on * size;
      final pull = Offset.lerp(at, (from + to) / 2, cut)!;
      path
        ..lineTo(from.dx, from.dy)
        ..conicTo(
          pull.dx,
          pull.dy,
          to.dx,
          to.dy,
          ui.lerpDouble(math.sqrt1_2, 1, cut)!,
        );
    }

    // The upper left corner is always cut. The other cut moves from the lower
    // left over to the upper right.
    final head = ui.lerpDouble(_lying, _hanging, t)!;
    path.moveTo(head, 0);
    corner(
      Offset(w, 0),
      left,
      down,
      ui.lerpDouble(Corner.card, _hanging, t)!,
      _cut * t,
    );
    corner(Offset(w, h), up, left, Corner.card, 0);
    corner(Offset(0, h), right, up, _lying, _cut * (1 - t));
    corner(Offset.zero, down, right, head, _cut);
    return path
      ..close()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: holeIn(s), radius: holeRadius));
  }
}

/// Paints a tag. The [end] colour marks the left end while it lies down.
class TagPainter extends CustomPainter {
  const TagPainter({
    required this.hang,
    required this.color,
    this.end,
    this.lift = 0,
  });

  final double hang;
  final Color color;
  final Color? end;

  /// How far it is off the page, 0 to 1.
  final double lift;

  @override
  void paint(Canvas canvas, Size size) {
    final shape = TagShape(hang);
    final path = shape.pathIn(size);
    if (lift > .01) {
      canvas.drawShadow(
        path,
        Colors.black.withValues(alpha: .6),
        14 * lift,
        false,
      );
    }
    canvas.drawPath(path, Paint()..color = color);
    final lying = 1 - hang.clamp(0.0, 1.0);
    if (end case final end? when lying > .01) {
      canvas.save();
      canvas.clipPath(path);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, TagShape.end, size.height),
        Paint()..color = end.withValues(alpha: end.a * lying),
      );
      canvas.restore();
    }
    canvas.drawCircle(
      shape.holeIn(size),
      shape.holeRadius + 1.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ui.lerpDouble(3, 4, hang.clamp(0, 1))!
        ..color = Plate.steel.fill,
    );
  }

  @override
  bool shouldRepaint(TagPainter old) =>
      old.hang != hang ||
      old.color != color ||
      old.end != end ||
      old.lift != lift;
}
