import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A hex bolt on its washer, seen from above.
///
/// A stripe of paint runs over the head and the washer, the way technicians
/// mark a bolt they have tightened. The two halves only line up when it is
/// tight.
class Bolt extends StatelessWidget {
  const Bolt({super.key, this.size = 26, this.loose = 0, this.trail = 0});

  final double size;

  /// 0 sits tight, 1 has all its turns to go.
  final double loose;

  /// How far the stripe runs on past the washer, as a share of the radius.
  final double trail;

  /// Turns between loose and tight.
  static const turns = 1.5;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: BoltPainter(
      loose: loose,
      trail: trail,
      paintColor: context.k.accent,
    ),
  );
}

class BoltPainter extends CustomPainter {
  const BoltPainter({
    required this.loose,
    required this.paintColor,
    this.trail = 0,
  });

  final double loose;
  final double trail;
  final Color paintColor;

  /// The stripe leaves through the middle of a flat side.
  static const _stripe = -math.pi / 6;

  static final Color _steel = Plate.steel.fill;
  static final Color _light = Color.lerp(_steel, Colors.white, .66)!;
  static final Color _dark = Color.lerp(_steel, Colors.black, .52)!;

  static Path _hexagon(Offset c, double radius, double turn) => Path()
    ..addPolygon([
      for (var i = 0; i < 6; i++)
        c + Offset.fromDirection(turn + i * math.pi / 3, radius),
    ], true);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final box = Rect.fromCircle(center: c, radius: r);
    final fine = r < 24;
    final turn = -loose * Bolt.turns * 2 * math.pi;
    final lift = loose.clamp(0.0, 1.0);
    final along = Offset.fromDirection(_stripe);

    // The washer, and the half of the stripe that stays where it is.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          box.topLeft,
          box.bottomRight,
          [_light, _steel, _dark],
          const [.1, .5, 1],
        ),
    );
    if (!fine) {
      canvas.drawCircle(
        c,
        r * .955,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .018
          ..color = _dark.withValues(alpha: .5),
      );
    }
    final stroke = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * (fine ? .3 : .2)
      ..color = paintColor;
    canvas.drawLine(
      c + along * r * .6,
      c + along * r * (trail > 0 ? 1 + trail : .9),
      stroke,
    );

    // The head throws a longer shadow while it stands off the washer.
    final head = r * .8 * (1 + .075 * lift);
    final drop = Offset(.35, 1) * r * (.035 + .15 * lift);
    canvas.drawPath(
      _hexagon(c + drop, head, turn),
      Paint()
        ..color = Colors.black.withValues(alpha: fine ? .34 : .46)
        ..maskFilter = fine
            ? null
            : MaskFilter.blur(BlurStyle.normal, r * (.03 + .07 * lift)),
    );

    // Every flat side catches the light by where it looks, not by its name.
    for (var i = 0; i < 6; i++) {
      final a = turn + i * math.pi / 3;
      final facing = math.cos(a + math.pi / 6 - (-math.pi * .7));
      canvas.drawPath(
        Path()..addPolygon([
          c,
          c + Offset.fromDirection(a, head),
          c + Offset.fromDirection(a + math.pi / 3, head),
        ], true),
        Paint()
          ..isAntiAlias = true
          ..color = Color.lerp(_dark, _light, .5 + .5 * facing)!,
      );
    }
    final face = head * math.cos(math.pi / 6) * .93;
    canvas.drawCircle(
      c,
      face,
      Paint()
        ..shader = ui.Gradient.linear(
          c - Offset(face, face),
          c + Offset(face, face),
          [_light, Color.lerp(_light, _steel, .7)!, _steel],
          const [.1, .55, 1],
        ),
    );

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn + _stripe);
    if (!fine) _marks(canvas, face);
    canvas.drawLine(Offset(head * .08, 0), Offset(head * .84, 0), stroke);
    canvas.restore();
  }

  /// What is stamped into the head, so that you see it turn.
  void _marks(Canvas canvas, double face) {
    final stamp = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = face * .05
      ..color = _dark.withValues(alpha: .6);
    for (final a in const [2.2, math.pi, -2.2]) {
      final d = Offset.fromDirection(a);
      canvas.drawLine(d * face * .5, d * face * .78, stamp);
    }
  }

  @override
  bool shouldRepaint(BoltPainter old) =>
      old.loose != loose || old.trail != trail || old.paintColor != paintColor;
}
