import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../theme/plates.dart';
import '../theme/type.dart';

/// A weight plate seen from the front: coloured rubber, a raised lip, cast
/// lettering and a steel hub.
class PlateDisc extends StatelessWidget {
  const PlateDisc({
    super.key,
    required this.plate,
    required this.size,
    this.top,
    this.bottom,
    this.turn = 0,
    this.detail = PlateDetail.full,
    this.child,
  });

  final Plate plate;
  final double size;

  /// Lettering cast into the upper and lower half, for example `KNURL` and
  /// `10 KG`. Ignored by [PlateDetail.simple].
  final String? top;
  final String? bottom;

  /// Rotation in turns. Light stays put while the plate rolls.
  final double turn;
  final PlateDetail detail;

  /// Shown in the middle, upright. Hides the hub.
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: PlatePainter(
        plate: plate,
        top: top,
        bottom: bottom,
        turn: turn,
        detail: detail,
        hub: child == null,
      ),
      child: child == null ? null : Center(child: child),
    ),
  );
}

enum PlateDetail {
  /// Lip, lettering, hub and bolts.
  full,

  /// Flat disc with three grip slots, for small sizes.
  simple,
}

class PlatePainter extends CustomPainter {
  PlatePainter({
    required this.plate,
    this.top,
    this.bottom,
    this.turn = 0,
    this.detail = PlateDetail.full,
    this.hub = true,
    this.openHole = false,
    this.maxSweep = 2.3,
  });

  /// Widest angle a word may span, in radians. Longer words shrink to fit.
  final double maxSweep;

  final Plate plate;
  final String? top;
  final String? bottom;
  final double turn;
  final PlateDetail detail;
  final bool hub;

  /// Leaves the centre hole see-through instead of painting it dark.
  final bool openHole;

  /// Hole and hub radius, as a share of the plate radius.
  static const holeShare = .115;
  static const hubShare = .33;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    if (r <= 0) return;
    final disc = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    if (openHole) {
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(disc.inflate(1))
          ..addOval(Rect.fromCircle(center: c, radius: r * holeShare)),
      );
    }

    final base = plate.fill;
    final dark = Color.lerp(base, const Color(0xFF000000), .26)!;
    final light = Color.lerp(base, const Color(0xFFFFFFFF), .22)!;
    final ink = plate.onFill;

    canvas.drawCircle(c, r, Paint()..color = base);

    if (detail == PlateDetail.simple) {
      canvas.translate(c.dx, c.dy);
      canvas.rotate(turn * 2 * math.pi);
      final slot = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * .09
        ..color = ink.withValues(alpha: .34);
      for (var i = 0; i < 3; i++) {
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * .82),
          i * 2 * math.pi / 3 - math.pi / 2 - .32,
          .64,
          false,
          slot,
        );
      }
      canvas.restore();
      return;
    }

    // Raised lip, lit from the upper left. The light does not turn.
    canvas.drawCircle(
      c,
      r * .95,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .1
        ..shader = ui.Gradient.linear(
          disc.topLeft,
          disc.bottomRight,
          [light, base, dark],
          [0, .5, 1],
        ),
    );
    canvas.drawCircle(
      c,
      r * .895,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * .012)
        ..color = dark.withValues(alpha: .55),
    );

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(turn * 2 * math.pi);
    final style = KType.make(
      r * .2,
      weight: 840,
      width: 125,
      height: 1,
      spacing: r * .012,
    ).tint(ink.withValues(alpha: .94));
    if (top != null) _arcText(canvas, top!, style, r * .6, up: true);
    if (bottom != null) _arcText(canvas, bottom!, style, r * .6, up: false);
    // Ribs left and right, so the spin reads even between the words.
    final rib = Paint()
      ..strokeWidth = r * .022
      ..strokeCap = StrokeCap.round
      ..color = ink.withValues(alpha: .3);
    for (final side in const [0.0, math.pi]) {
      for (var i = -1; i <= 1; i++) {
        final d = Offset.fromDirection(side + i * .085);
        canvas.drawLine(d * r * .54, d * r * .8, rib);
      }
    }
    canvas.restore();

    if (hub) _paintHub(canvas, c, r);
    canvas.restore();
  }

  void _paintHub(Canvas canvas, Offset c, double r) {
    final h = r * hubShare;
    final rect = Rect.fromCircle(center: c, radius: h);
    canvas.drawCircle(
      c,
      h,
      Paint()
        ..shader = ui.Gradient.linear(
          rect.topLeft,
          rect.bottomRight,
          const [Color(0xFFF0F3F5), Color(0xFFB4BCC5), Color(0xFF7D8792)],
          const [0, .5, 1],
        ),
    );
    canvas.drawCircle(
      c,
      h,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * .014)
        ..color = const Color(0x66000000),
    );
    final bolt = Paint()..color = const Color(0xFF59626D);
    for (var i = 0; i < 6; i++) {
      final a = turn * 2 * math.pi + i * math.pi / 3;
      canvas.drawCircle(c + Offset.fromDirection(a, h * .7), r * .022, bolt);
    }
    if (!openHole) {
      canvas.drawCircle(
        c,
        r * holeShare,
        Paint()..color = const Color(0xFF14171B),
      );
    }
    canvas.drawCircle(
      c,
      r * holeShare,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, r * .018)
        ..color = const Color(0xFF6A737E),
    );
  }

  void _arcText(
    Canvas canvas,
    String text,
    TextStyle style,
    double radius, {
    required bool up,
  }) {
    List<TextPainter> lay(TextStyle style) => [
      for (final ch in text.characters)
        TextPainter(
          text: TextSpan(text: ch, style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    // Letters stand on a circle, so spread them along its middle line.
    final mid = radius + style.fontSize! * .36;
    double sweepOf(List<TextPainter> g) =>
        g.fold(0.0, (s, g) => s + g.width) / mid;

    var glyphs = lay(style);
    if (sweepOf(glyphs) > maxSweep) {
      final shrink = maxSweep / sweepOf(glyphs);
      for (final g in glyphs) {
        g.dispose();
      }
      glyphs = lay(
        style.copyWith(
          fontSize: style.fontSize! * shrink,
          letterSpacing: (style.letterSpacing ?? 0) * shrink,
        ),
      );
    }
    final height = glyphs.isEmpty ? 0.0 : glyphs.first.height;
    final sweep = sweepOf(glyphs);
    var a = -sweep / 2;
    for (final g in glyphs) {
      final step = g.width / mid;
      canvas.save();
      canvas.rotate(up ? a + step / 2 : -(a + step / 2));
      canvas.translate(0, up ? -mid : mid);
      g.paint(canvas, Offset(-g.width / 2, -height / 2));
      canvas.restore();
      a += step;
      g.dispose();
    }
  }

  @override
  bool shouldRepaint(PlatePainter old) =>
      old.plate != plate ||
      old.turn != turn ||
      old.top != top ||
      old.bottom != bottom ||
      old.detail != detail ||
      old.hub != hub ||
      old.openHole != openHole ||
      old.maxSweep != maxSweep;
}
