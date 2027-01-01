import 'dart:math' as math;
import 'dart:ui' show ClipOp;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The empty inside of a locker: a dark box with a shelf and a hook.
class LockerBoxPainter extends CustomPainter {
  const LockerBoxPainter({required this.floor});

  final Color floor;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    final w = size.width;
    final h = size.height;
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(5)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(floor, Colors.black, .75)!,
            Color.lerp(floor, Plate.steel.fill, .24)!,
          ],
        ).createShader(box),
    );
    final edge = Paint()
      ..color = Plate.steel.fill.withValues(alpha: .5)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(4, h * .2), Offset(w - 4, h * .2), edge);
    canvas.drawPath(
      Path()
        ..moveTo(w * .68, h * .2)
        ..lineTo(w * .68, h * .27)
        ..arcToPoint(
          Offset(w * .78, h * .27),
          radius: Radius.circular(w * .05),
          clockwise: false,
        ),
      edge,
    );
  }

  @override
  bool shouldRepaint(LockerBoxPainter old) => old.floor != floor;
}

/// A little steel door that turns around its left edge.
class LockerDoorPainter extends CustomPainter {
  LockerDoorPainter({
    required this.turn,
    required this.lit,
    required this.number,
    required this.broken,
    required this.floor,
  }) : super(repaint: Listenable.merge([turn, lit]));

  /// Radians the door is open. It bounces off its frame below zero.
  final Animation<double> turn;

  /// 1 in full light, 0 when another kind of locker is asked for.
  final Animation<double> lit;

  /// The stamped number, laid out.
  final TextPainter number;
  final bool broken;

  /// Colour of the cabinet around it.
  final Color floor;

  static const _round = Radius.circular(5);

  @override
  void paint(Canvas canvas, Size size) {
    final angle = turn.value.abs();
    canvas.save();
    _swing(canvas, size, angle);
    final door = RRect.fromRectAndRadius(Offset.zero & size, _round);
    if (angle < math.pi / 2) {
      _front(canvas, size, door);
    } else {
      _back(canvas, size, door);
    }
    // Less light falls on it the further it turns away.
    final shade = math.sin(angle) * .34;
    if (shade > .01) {
      canvas.drawRRect(
        door,
        Paint()..color = Colors.black.withValues(alpha: shade),
      );
    }
    canvas.restore();

    final dark = (1 - lit.value).clamp(0.0, 1.0) * .8;
    if (dark > .01) {
      final night = Paint()..color = floor.withValues(alpha: dark);
      final box = (Offset.zero & size).inflate(1);
      canvas.drawRect(box, night);
      // The part of an open door that sticks out of its box.
      canvas.save();
      canvas.clipRect(box, clipOp: ClipOp.difference);
      _swing(canvas, size, angle);
      canvas.drawRRect(door, night);
      canvas.restore();
    }
  }

  /// Turns everything drawn after it around the left edge, towards the viewer.
  void _swing(Canvas canvas, Size size, double angle) => canvas
    ..translate(0, size.height / 2)
    ..transform(
      (Matrix4.identity()
            ..setEntry(3, 2, .19 / size.width)
            ..rotateY(angle))
          .storage,
    )
    ..translate(0, -size.height / 2);

  void _front(Canvas canvas, Size size, RRect door) {
    final w = size.width;
    final h = size.height;
    final steel = broken
        ? Color.lerp(Plate.steel.fill, floor, .42)!
        : Plate.steel.fill;
    canvas.drawRRect(
      door,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(steel, Colors.white, broken ? .1 : .55)!,
            Color.lerp(steel, Colors.white, broken ? 0 : .12)!,
            Color.lerp(steel, Colors.black, .12)!,
          ],
          stops: const [0, .5, 1],
        ).createShader(door.outerRect),
    );
    if (!broken) {
      canvas.save();
      canvas.clipRRect(door);
      canvas.drawPath(
        Path()
          ..moveTo(w * .5, 0)
          ..lineTo(w * .78, 0)
          ..lineTo(w * .2, h)
          ..lineTo(w * -.08, h)
          ..close(),
        Paint()..color = Colors.white.withValues(alpha: .2),
      );
      canvas.restore();
    }
    canvas.drawRRect(
      door.deflate(.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: broken ? .12 : .45),
    );

    final cut = Paint()
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = h * .12 + i * h * .058;
      canvas.drawLine(
        Offset(w * .3, y + 1.2),
        Offset(w * .7, y + 1.2),
        cut..color = Colors.white.withValues(alpha: broken ? .1 : .5),
      );
      canvas.drawLine(
        Offset(w * .3, y),
        Offset(w * .7, y),
        cut..color = floor.withValues(alpha: .6),
      );
    }

    final handle = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * .85, h * .46, w * .065, h * .2),
      const Radius.circular(2),
    );
    canvas.drawRRect(
      handle.shift(const Offset(.8, .8)),
      Paint()..color = Colors.white.withValues(alpha: broken ? .12 : .6),
    );
    canvas.drawRRect(handle, Paint()..color = floor.withValues(alpha: .75));

    number.paint(
      canvas,
      Offset((w - number.width) / 2, h * .56 - number.height / 2),
    );
    if (broken) _tape(canvas, size, door);
  }

  /// Yellow and black tape across the door.
  void _tape(Canvas canvas, Size size, RRect door) {
    final w = size.width;
    final reach = w * .85;
    final half = w * .1;
    canvas.save();
    canvas.clipRRect(door);
    canvas.translate(w * .5, size.height * .82);
    canvas.rotate(-.3);
    final strip = Rect.fromLTRB(-reach, -half, reach, half);
    canvas.drawRect(strip, Paint()..color = Plate.yellow.fill);
    canvas.clipRect(strip);
    final stripe = Paint()..color = Plate.yellow.onFill;
    final step = half * 1.9;
    for (var x = -reach - step; x < reach; x += step * 1.6) {
      canvas.drawPath(
        Path()
          ..moveTo(x, half)
          ..lineTo(x + step * .8, half)
          ..lineTo(x + step * 1.7, -half)
          ..lineTo(x + step * .9, -half)
          ..close(),
        stripe,
      );
    }
    canvas.restore();
  }

  /// What you see of it once it is wide open: the folded edge and bare metal.
  void _back(Canvas canvas, Size size, RRect door) {
    canvas.drawRRect(
      door,
      Paint()..color = Color.lerp(Plate.steel.fill, Colors.white, .1)!,
    );
    canvas.drawRRect(
      door.deflate(size.width * .09),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = floor.withValues(alpha: .4),
    );
  }

  @override
  bool shouldRepaint(LockerDoorPainter old) =>
      old.number != number || old.broken != broken || old.floor != floor;
}
