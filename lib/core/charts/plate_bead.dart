import 'dart:math' as math;
import 'dart:ui';

/// The handle of a chart: a small plate that leads the line while it is drawn,
/// rests at its end, and rolls to your finger when you read a value.
class PlateBead {
  const PlateBead({required this.fill, required this.slot});

  final Color fill;

  /// The grip slots and the hole. They show once the plate is big enough.
  final Color slot;

  /// Radius at rest, and while it rolls.
  static const rest = 4.5;
  static const rolling = 9.0;

  /// How far the bead has turned, in radians, after rolling [distance] pixels.
  static double turnFor(double distance) => distance / rolling;

  /// [smear] is how far it turns within one frame. Fast slots run together,
  /// the way they do on a real plate.
  void paint(
    Canvas canvas,
    Offset at, {
    required double radius,
    double turn = 0,
    double smear = 0,
  }) {
    if (radius <= 0) return;
    canvas.drawCircle(at, radius, Paint()..color = fill);
    final detail = ((radius - 5.5) / 2.5).clamp(0.0, 1.0);
    if (detail == 0) return;
    const third = 2 * math.pi / 3;
    final sweep = math.min(math.pi * .36 + smear.abs(), third);
    final blur = (smear.abs() / third).clamp(0.0, 1.0);
    final groove = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = radius * .17
      ..color = slot.withValues(alpha: (.66 - .3 * blur) * detail);
    final ring = Rect.fromCircle(center: at, radius: radius * .64);
    for (var i = 0; i < 3; i++) {
      canvas.drawArc(ring, turn + i * third, sweep, false, groove);
    }
    canvas.drawCircle(
      at,
      radius * .17,
      Paint()..color = slot.withValues(alpha: .8 * detail),
    );
  }
}
