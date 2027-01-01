import 'dart:math' as math;
import 'dart:ui';

import '../theme/plates.dart';
import 'rig.dart';

/// Equipment for [MotionClip]s. All sizes are in rig units, y up.
abstract final class Props {
  static Paint fill(Color c) => Paint()..color = c;

  static Paint stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static RRect box(
    double l,
    double b,
    double r,
    double t, [
    double round = 1,
  ]) => RRect.fromRectAndRadius(
    Rect.fromLTRB(l, math.min(b, t), r, math.max(b, t)),
    Radius.circular(round),
  );

  /// A plate seen from the side of the lifter: the full disc.
  static void disc(
    Canvas canvas,
    Offset at,
    double r,
    Plate plate, {
    double turn = 0,
  }) {
    final base = plate.fill;
    final dark = Color.lerp(base, const Color(0xFF000000), .28)!;
    canvas.drawCircle(at, r, fill(base));
    canvas.drawCircle(at, r * .86, stroke(dark, r * .07));
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turn);
    final slot = stroke(plate.onFill.withValues(alpha: .3), r * .09);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: r * .62),
        i * 2.0944,
        .8,
        false,
        slot,
      );
    }
    canvas.restore();
    canvas.drawCircle(at, r * .25, fill(const Color(0xFFB9C1CA)));
    canvas.drawCircle(at, r * .1, fill(const Color(0xFF22262C)));
  }

  /// A loaded barbell in side view, drawn behind the lifter. [at] finds the bar.
  static PropPainter barbellBehind(
    Offset Function(Skeleton b) at, {
    double radius = 12.9,
    Plate? plate,
  }) =>
      (canvas, p) => disc(canvas, at(p.body), radius, plate ?? p.style.plate);

  /// The near end of that bar, drawn over the hand.
  static PropPainter barEnd(Offset Function(Skeleton b) at) => (canvas, p) {
    final c = at(p.body);
    canvas.drawCircle(c, 2.5, fill(p.style.steelDark));
    canvas.drawCircle(c, 1.7, fill(p.style.steel));
  };

  /// A loaded barbell in front view, through both hands.
  static PropPainter barbellFront({
    double overhang = 15,
    double radius = 12.9,
    Plate? plate,
  }) => (canvas, p) {
    final a = p.body.handFar;
    final b = p.body.hand;
    final u = (b - a) / math.max(.01, (b - a).distance);
    final l = a - u * overhang;
    final r = b + u * overhang;
    canvas.drawLine(l, r, stroke(p.style.steel, 1.7));
    for (final (end, dir) in [(l, 1.0), (r, -1.0)]) {
      for (final (i, size) in [radius, radius * .78].indexed) {
        final c = end + u * dir * (5.2 - i * 3.6);
        final color = (plate ?? p.style.plate).fill;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: 3.1, height: size * 2),
            const Radius.circular(1.2),
          ),
          fill(
            i == 0 ? color : Color.lerp(color, const Color(0xFF000000), .22)!,
          ),
        );
      }
    }
  };

  /// Dumbbells in both hands. In side view you see them end on, in front view
  /// from the side.
  static PropPainter dumbbells({
    bool near = true,
    bool far = false,
    double r = 4.3,
    double angle = 0,
  }) => (canvas, p) {
    final color = p.style.plate.fill;
    final dark = Color.lerp(color, const Color(0xFF000000), .35)!;
    void one(Offset c, Color color) {
      if (p.body.view == FigureView.side) {
        final hex = Path();
        for (var i = 0; i < 6; i++) {
          final v = c + Offset.fromDirection(i * math.pi / 3 + math.pi / 6, r);
          i == 0 ? hex.moveTo(v.dx, v.dy) : hex.lineTo(v.dx, v.dy);
        }
        canvas.drawPath(hex..close(), fill(color));
        canvas.drawCircle(c, r * .34, fill(p.style.steel));
        return;
      }
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(angle);
      canvas.drawLine(
        const Offset(-4, 0),
        const Offset(4, 0),
        stroke(p.style.steel, 1.5),
      );
      for (final s in const [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(s * 5.6, 0),
              width: 4,
              height: r * 2,
            ),
            const Radius.circular(1),
          ),
          fill(color),
        );
      }
      canvas.restore();
    }

    if (far) one(p.body.handFar, dark);
    if (near) one(p.body.hand, color);
  };

  /// A kettlebell hanging from both hands, in line with the arms.
  static PropPainter kettlebell({double r = 5.8, bool upright = false}) =>
      (canvas, p) {
        final h = p.body.hand;
        var d = upright ? const Offset(0, -1) : h - p.body.elbow;
        d = d / math.max(.01, d.distance);
        final c = h + d * (r + 1.6);
        canvas.drawArc(
          Rect.fromCircle(center: h + d * 1.4, radius: 3),
          0,
          math.pi * 2,
          false,
          stroke(p.style.steelDark, 1.6),
        );
        canvas.drawCircle(c, r, fill(p.style.plate.fill));
        canvas.drawCircle(
          c,
          r * .5,
          fill(p.style.plate.onFill.withValues(alpha: .28)),
        );
      };

  /// A padded bench from [left] to [right] with its top at [top].
  static PropPainter bench({
    required double left,
    required double right,
    double top = 24,
  }) => (canvas, p) {
    final legs = stroke(p.style.steelDark, 2);
    for (final x in [left + 5, right - 5]) {
      canvas.drawLine(Offset(x, 0), Offset(x, top - 3), legs);
      canvas.drawLine(Offset(x - 4, .8), Offset(x + 4, .8), legs);
    }
    canvas.drawRRect(box(left, top - 5, right, top, 2), fill(p.style.pad));
    canvas.drawRRect(box(left, top - 1.6, right, top, 1), fill(p.style.padTop));
  };

  /// A plyo box or step.
  static PropPainter block({
    required double left,
    required double right,
    required double top,
  }) => (canvas, p) {
    canvas.drawRRect(box(left, 0, right, top, 1.4), fill(p.style.pad));
    canvas.drawRRect(box(left, top - 2, right, top, 1), fill(p.style.padTop));
  };

  /// A thin mat on the floor.
  static PropPainter mat({required double left, required double right}) =>
      (canvas, p) => canvas.drawRRect(
        box(left, 0, right, 1.5, .7),
        fill(p.style.plate.fill.withValues(alpha: .55)),
      );

  /// A cable from a pulley at [from] to wherever [to] is, with a frame and a
  /// weight stack that rises as the cable is pulled.
  static PropPainter cable({
    required Offset from,
    required Offset Function(Skeleton b) to,
    required double rest,
    double frameX = 40,
    double frameTop = 98,
  }) => (canvas, p) {
    final frame = stroke(p.style.steelDark, 2.4);
    canvas.drawLine(Offset(frameX, 0), Offset(frameX, frameTop), frame);
    canvas.drawLine(Offset(frameX, frameTop), Offset(from.dx, frameTop), frame);
    canvas.drawLine(
      Offset(from.dx, frameTop),
      from,
      stroke(p.style.steelDark, 1.6),
    );
    final hand = to(p.body);
    canvas.drawLine(from, hand, stroke(p.style.steel, .9));
    final lift = ((from - hand).distance - rest).clamp(0.0, 46.0);
    for (var i = 0; i < 7; i++) {
      final moving = i >= 4;
      final y = 3 + i * 4.3 + (moving ? lift : 0);
      canvas.drawRRect(
        box(frameX - 5, y, frameX + 5, y + 3.6, .6),
        fill(moving ? p.style.plate.fill : p.style.pad),
      );
    }
    canvas.drawCircle(from, 2.3, fill(p.style.steelDark));
    canvas.drawCircle(from, 1, fill(p.style.steel));
  };
}
