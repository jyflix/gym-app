import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A fork and a knife in steel, with the grip of a barbell.
///
/// Side by side across a plate they say what they say in any restaurant:
/// finished.
class CutleryPainter extends CustomPainter {
  const CutleryPainter({required this.knife});

  final bool knife;

  /// Width of a piece, as a share of its length.
  static const slim = .125;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a grid of 25 by 200.
    canvas.scale(size.width / 25, size.height / 200);
    final steel = Plate.steel.fill;
    final metal = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(3, 0),
        const Offset(22, 0),
        [
          Color.lerp(steel, Colors.white, .66)!,
          steel,
          Color.lerp(steel, Colors.black, .46)!,
        ],
        const [0, .48, 1],
      );
    canvas.drawPath(knife ? _blade() : _tines(), metal);
    final grip = RRect.fromLTRBR(7, 110, 18, 199, const Radius.circular(5.5));
    canvas
      ..drawRRect(grip, metal)
      ..drawRect(const Rect.fromLTRB(6, 105, 19, 111), metal)
      ..save()
      ..clipRect(const Rect.fromLTRB(7, 120, 18, 184));
    final cut = Paint()
      ..color = Colors.black.withValues(alpha: .32)
      ..strokeWidth = .9;
    for (var y = 106.0; y < 188; y += 3.7) {
      canvas
        ..drawLine(Offset(6.5, y), Offset(18.5, y + 12), cut)
        ..drawLine(Offset(18.5, y), Offset(6.5, y + 12), cut);
    }
    canvas.restore();
  }

  Path _tines() {
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final x = 2.2 + i * 5.73;
      path.addRRect(
        RRect.fromLTRBR(x, 1, x + 3.4, 54, const Radius.circular(1.7)),
      );
    }
    return path
      ..moveTo(2.2, 44)
      ..lineTo(22.8, 44)
      ..cubicTo(22.8, 66, 15.6, 62, 15, 82)
      ..lineTo(15, 107)
      ..lineTo(10, 107)
      ..lineTo(10, 82)
      ..cubicTo(9.4, 62, 2.2, 66, 2.2, 44)
      ..close();
  }

  Path _blade() => Path()
    ..moveTo(17.5, 1)
    ..cubicTo(6, 10, 4.4, 40, 5, 92)
    ..quadraticBezierTo(5.4, 98, 9.5, 99)
    ..lineTo(9.5, 107)
    ..lineTo(15.5, 107)
    ..lineTo(17.5, 99)
    ..close();

  @override
  bool shouldRepaint(CutleryPainter old) => old.knife != knife;
}
