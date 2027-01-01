import 'dart:math' as math;
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

/// The frame that looks for a pass. Four corners while it searches. Once it has
/// one they close to a ring around the person, and the ring runs down until the
/// gate is free again.
class GateRing extends CustomPainter {
  const GateRing({
    required this.frame,
    required this.face,
    required this.closed,
    required this.moved,
    required this.left,
    required this.color,
    required this.searching,
  });

  /// Where it looks for passes.
  final Rect frame;

  /// Where it ends up, around the portrait.
  final Rect face;

  /// How far the corners have closed, 0 to 1. May pass 1 for a moment.
  final double closed;

  /// How far it has moved from [frame] to [face].
  final double moved;

  /// How much of the ring is left to run down, 1 to 0.
  final double left;

  /// The colour of the answer, and of the search.
  final Color color;
  final Color searching;

  static const _corner = 46.0;
  static const _width = 7.0;

  /// Where the ring is for a given state.
  static Rect rectOf(Rect frame, Rect face, double closed, double moved) {
    final size = lerpDouble(frame.width, face.width, closed)!;
    return Rect.fromCenter(
      center: Offset.lerp(frame.center, face.center, moved)!,
      width: size,
      height: size,
    );
  }

  /// A rounded square that starts at the middle of its top side, so that every
  /// corner sits in the middle of its quarter.
  static Path _outline(Rect r, double radius) {
    final c = Radius.circular(radius);
    return Path()
      ..moveTo(r.center.dx, r.top)
      ..lineTo(r.right - radius, r.top)
      ..arcToPoint(Offset(r.right, r.top + radius), radius: c)
      ..lineTo(r.right, r.bottom - radius)
      ..arcToPoint(Offset(r.right - radius, r.bottom), radius: c)
      ..lineTo(r.left + radius, r.bottom)
      ..arcToPoint(Offset(r.left, r.bottom - radius), radius: c)
      ..lineTo(r.left, r.top + radius)
      ..arcToPoint(Offset(r.left + radius, r.top), radius: c)
      ..close();
  }

  /// The line of the frame for a given state.
  static Path outlineOf(Rect frame, Rect face, double closed, double moved) {
    final rect = rectOf(frame, face, closed, moved);
    final round = rect.width / 2;
    final radius = lerpDouble(_corner, round, closed.clamp(0, 1))!;
    return _outline(rect, math.min(radius, round));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = closed.clamp(0.0, 1.0);
    final outline = outlineOf(frame, face, closed, moved);
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(searching, color, t)!;
    final line = outline.computeMetrics().firstOrNull;
    if (line == null) return;

    if (t >= 1 && left < 1) {
      canvas.drawPath(
        outline,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = _width
          ..color = color.withValues(alpha: .22),
      );
      if (left > 0) {
        canvas.drawPath(line.extractPath(0, line.length * left), ink);
      }
      return;
    }
    // Each corner keeps its place and grows both ways until they meet.
    final quarter = line.length / 4;
    final half = quarter / 2 * lerpDouble(.5, 1, t)!;
    for (var i = 0; i < 4; i++) {
      final middle = quarter * (i + .5);
      canvas.drawPath(line.extractPath(middle - half, middle + half), ink);
    }
  }

  @override
  bool shouldRepaint(GateRing old) =>
      old.frame != frame ||
      old.face != face ||
      old.closed != closed ||
      old.moved != moved ||
      old.left != left ||
      old.color != color ||
      old.searching != searching;
}

/// Dims what the camera sees around the frame, so that the eye goes there.
class GateScrim extends CustomPainter {
  const GateScrim({required this.hole, required this.dim});

  final Path hole;
  final double dim;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(hole, Offset.zero),
    Paint()..color = Colors.black.withValues(alpha: dim),
  );

  @override
  bool shouldRepaint(GateScrim old) => old.dim != dim || old.hole != hole;
}
