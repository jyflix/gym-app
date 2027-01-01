import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The rim of the pass: a band of knurled steel, rows of tiny pyramids that
/// catch a light which moves over them.
class SteelEdge extends StatelessWidget {
  const SteelEdge({
    super.key,
    required this.light,
    this.width = 13,
    this.radius = 30,
    this.pitch = 6.4,
  });

  /// Where the light is, as a share of the width and height.
  final ValueListenable<Offset> light;
  final double width;
  final double radius;

  /// Distance between two pyramids.
  final double pitch;

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _SteelEdgePainter(light, width, radius, pitch),
    ),
  );
}

class _SteelEdgePainter extends CustomPainter {
  _SteelEdgePainter(this.light, this.width, this.radius, this.pitch)
    : super(repaint: light);

  final ValueListenable<Offset> light;
  final double width;
  final double radius;
  final double pitch;

  Size? _size;
  Float32List _points = Float32List(0);

  /// Centre and roundness of every pyramid. The band is a little bar, so it
  /// gets darker toward both of its edges.
  Float32List _pyramids = Float32List(0);

  /// Three corners for each of the four faces, filled again for every frame.
  Int32List _colors = Int32List(0);

  void _layout(Size size) {
    if (_size == size) return;
    _size = size;
    final half = size.center(Offset.zero);
    final box = half - Offset(radius, radius);

    /// How deep inside the card a point lies.
    double depth(double x, double y) {
      final qx = (x - half.dx).abs() - box.dx;
      final qy = (y - half.dy).abs() - box.dy;
      final out = math.sqrt(
        math.pow(math.max(qx, 0), 2) + math.pow(math.max(qy, 0), 2),
      );
      return radius - out - math.min(math.max(qx, qy), 0);
    }

    final points = <double>[];
    final pyramids = <double>[];
    final a = pitch / 2;
    var row = 0;
    for (var y = 0.0; y < size.height + pitch; y += a, row++) {
      for (var x = row.isOdd ? a : 0.0; x < size.width + pitch; x += pitch) {
        final d = depth(x, y);
        if (d < -pitch || d > width + pitch) continue;
        final t = (d / width).clamp(0.0, 1.0);
        pyramids.addAll([x, y, math.sin(math.pi * (.08 + .84 * t))]);
        final corners = [(x - a, y), (x, y - a), (x + a, y), (x, y + a)];
        for (var i = 0; i < 4; i++) {
          final (ax, ay) = corners[i];
          final (bx, by) = corners[(i + 1) % 4];
          points.addAll([x, y, ax, ay, bx, by]);
        }
      }
    }
    _points = Float32List.fromList(points);
    _pyramids = Float32List.fromList(pyramids);
    _colors = Int32List(_pyramids.length * 4);
  }

  /// Directions the four faces of a pyramid look in, matching [_layout].
  static const _faces = [(-.7, -.7), (.7, -.7), (.7, .7), (-.7, .7)];

  @override
  void paint(Canvas canvas, Size size) {
    _layout(size);
    final lx = light.value.dx * size.width;
    final ly = light.value.dy * size.height;
    final colors = _colors;
    var c = 0;
    for (var i = 0; i < _pyramids.length; i += 3) {
      final dx = lx - _pyramids[i];
      final dy = ly - _pyramids[i + 1];
      final shade = _pyramids[i + 2];
      final far = math.sqrt(dx * dx + dy * dy) + .001;
      final glow = math.exp(-far * far / 21000);
      for (final (fx, fy) in _faces) {
        final facing = math.max(0.0, (dx * fx + dy * fy) / far);
        final v =
            (.13 + .33 * shade) * (1 - .34 * fx - .46 * fy) +
            glow * (.2 + .62 * facing) * (.3 + .7 * shade);
        final g = (v.clamp(0, 1) * 255).round();
        // Steel: a little blue in the shade, neutral where it shines.
        final b = math.min(255, (g * 1.05 + 7).round());
        final color = 0xFF << 24 | g << 16 | math.min(255, g + 2) << 8 | b;
        colors[c++] = color;
        colors[c++] = color;
        colors[c++] = color;
      }
    }

    final outer = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final inner = outer.deflate(width);
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRRect(outer)
        ..addRRect(inner),
    );
    canvas.drawVertices(
      ui.Vertices.raw(ui.VertexMode.triangles, _points, colors: colors),
      BlendMode.dst,
      Paint(),
    );
    canvas.restore();

    // A bright line where the rim starts and a groove where the face begins.
    final line = Paint()..style = PaintingStyle.stroke;
    canvas.drawRRect(
      outer.deflate(.6),
      line
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: .4),
    );
    canvas.drawRRect(
      inner.inflate(.5),
      line
        ..strokeWidth = 1.6
        ..color = Plate.steel.onFill.withValues(alpha: .8),
    );
  }

  @override
  bool shouldRepaint(_SteelEdgePainter old) =>
      old.light != light ||
      old.width != width ||
      old.radius != radius ||
      old.pitch != pitch;
}
