import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Measures of a dinner plate, as shares of its radius.
abstract final class PlateShape {
  /// Middle line of the rim.
  static const rim = .838;

  /// Width of what is glazed on the rim.
  static const band = .21;

  /// The flat middle, where food and numbers go.
  static const well = .695;
}

/// Empty parts of a rim.
final Color bareRim = Color.lerp(Plate.white.fill, Plate.steel.fill, .36)!;

/// Paints a white plate around the origin: a lit lip, a flat rim and a well
/// that sinks in. The light comes from the upper left and does not turn.
void paintPorcelain(Canvas canvas, double r, {double well = PlateShape.well}) {
  final base = Plate.white.fill;
  final shade = Color.lerp(base, Plate.steel.fill, .58)!;
  Paint lit(double radius, List<Color> colors, List<double> stops) {
    final box = Rect.fromCircle(center: Offset.zero, radius: radius);
    return Paint()
      ..shader = ui.Gradient.linear(
        box.topLeft,
        box.bottomRight,
        colors,
        stops,
      );
  }

  canvas
    ..drawCircle(
      Offset.zero,
      r,
      lit(r, [Colors.white, base, shade], const [.1, .5, .95]),
    )
    ..drawCircle(Offset.zero, r * .968, Paint()..color = base);
  // The edge of the well: in shadow where the light comes from, bright on the
  // far side.
  final edge = r * (well + .024);
  canvas
    ..drawCircle(
      Offset.zero,
      edge,
      lit(edge, [shade, base, Colors.white], const [.12, .5, .9]),
    )
    ..drawCircle(
      Offset.zero,
      r * well,
      lit(
        r * well,
        [Color.lerp(base, shade, .26)!, Colors.white],
        const [.05, .8],
      ),
    );
}

/// The part of a ring that starts at [from] and runs clockwise for [sweep],
/// with round ends that reach half a [band] further.
Path ringPart(double mid, double band, double from, double sweep) {
  final outer = Rect.fromCircle(center: Offset.zero, radius: mid + band / 2);
  final inner = Rect.fromCircle(center: Offset.zero, radius: mid - band / 2);
  final s = math.max(sweep, .0001);
  Rect end(double at) =>
      Rect.fromCircle(center: Offset.fromDirection(at, mid), radius: band / 2);
  return Path()
    ..addArc(outer, from, s)
    ..arcTo(end(from + s), from + s, math.pi, false)
    ..arcTo(inner, from + s, -s, false)
    ..arcTo(end(from), from + math.pi, math.pi, false)
    ..close();
}

/// Sets type along a rim. Keeps every letter it has set, so a plate can be drawn
/// again on every frame while it moves. Dispose it with the plate.
class RimType {
  final Map<TextStyle, Map<String, TextPainter>> _cases = {};

  TextPainter _letter(String char, TextStyle style) {
    // Colours and sizes of old themes don't pile up.
    if (_cases.length > 12 && !_cases.containsKey(style)) clear();
    return (_cases[style] ??= {})[char] ??= TextPainter(
      text: TextSpan(text: char, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  double widthOf(String text, TextStyle style) =>
      text.characters.fold(0, (sum, c) => sum + _letter(c, style).width);

  /// Paints [text] on a circle of [radius], centred on [angle] (clockwise from
  /// three o'clock, like all canvas angles). On the lower half it stands the
  /// other way up, so nobody has to turn their head.
  void paint(
    Canvas canvas,
    String text,
    TextStyle style, {
    required double radius,
    required double angle,
  }) {
    final low = math.sin(angle) > .2;
    final turn = angle + math.pi / 2;
    var at = -widthOf(text, style) / 2;
    for (final char in text.characters) {
      final glyph = _letter(char, style);
      final middle = (at + glyph.width / 2) / radius;
      canvas
        ..save()
        ..rotate(low ? turn + math.pi - middle : turn + middle)
        ..translate(0, low ? radius : -radius);
      glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
      canvas.restore();
      at += glyph.width;
    }
  }

  void clear() {
    for (final letters in _cases.values) {
      for (final p in letters.values) {
        p.dispose();
      }
    }
    _cases.clear();
  }

  void dispose() => clear();
}
