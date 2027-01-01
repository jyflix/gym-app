import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A length of steel bar, lit from one side. Free time is knurled, because that
/// is where you can still grab it.
class SteelPainter extends CustomPainter {
  const SteelPainter({
    required this.axis,
    this.thickness = 8,
    this.knurled = false,
    this.faded,
  });

  /// The way the bar runs. It fills the whole length.
  final Axis axis;
  final double thickness;
  final bool knurled;

  /// Mixes the steel halfway into this colour, for what is over. Not see-through,
  /// so lengths of bar can overlap.
  final Color? faded;

  @override
  void paint(Canvas canvas, Size size) {
    final upright = axis == Axis.vertical;
    final c = size.center(Offset.zero);
    final r = upright
        ? Rect.fromLTRB(
            c.dx - thickness / 2,
            0,
            c.dx + thickness / 2,
            size.height,
          )
        : Rect.fromLTRB(
            0,
            c.dy - thickness / 2,
            size.width,
            c.dy + thickness / 2,
          );
    final steel = Plate.steel.fill;
    Color shade(Color to, double by) {
      final color = Color.lerp(steel, to, by)!;
      return faded == null ? color : Color.lerp(faded, color, .5)!;
    }

    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          r.topLeft,
          upright ? r.topRight : r.bottomLeft,
          [shade(Colors.white, .62), shade(steel, 0), shade(Colors.black, .36)],
          const [0, .48, 1],
        ),
    );
    if (!knurled) return;
    canvas.save();
    canvas.clipRect(r);
    final cut = Paint()
      ..color = Colors.black.withValues(alpha: .34)
      ..strokeWidth = .9;
    final length = upright ? r.height : r.width;
    const pitch = 3.4;
    for (var at = -thickness; at < length + thickness; at += pitch) {
      final (a, b) = upright
          ? (
              Offset(r.left, r.top + at),
              Offset(r.right, r.top + at + thickness * .9),
            )
          : (
              Offset(r.left + at, r.top),
              Offset(r.left + at + thickness * .9, r.bottom),
            );
      canvas.drawLine(a, b, cut);
      final (e, f) = upright
          ? (Offset(r.right, a.dy), Offset(r.left, b.dy))
          : (Offset(a.dx, r.bottom), Offset(b.dx, r.top));
      canvas.drawLine(e, f, cut);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SteelPainter old) =>
      old.axis != axis ||
      old.thickness != thickness ||
      old.knurled != knurled ||
      old.faded != faded;
}
