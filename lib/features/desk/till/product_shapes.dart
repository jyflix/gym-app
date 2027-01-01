import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Draws one product in a box of 64 by 76, standing on its lower edge.
typedef DrawProduct = void Function(Canvas canvas);

/// Pictures of what the club sells, by product id.
const Map<String, DrawProduct> productShapes = {
  'water': _water,
  'electrolyte': _electrolyte,
  'cold_brew': _coldBrew,
  'shake': _shake,
  'vegan_shake': _veganShake,
  'bar': _bar,
  'banana': _banana,
  'trail_mix': _trailMix,
  'whey_tub': _wheyTub,
  'creatine': _creatine,
  'straps': _straps,
  'belt': _belt,
  'wraps': _wraps,
  'chalk': _chalk,
  'tee': _tee,
  'towel': _towel,
};

final _blue = Plate.blue.fill;
final _green = Plate.green.fill;
final _yellow = Plate.yellow.fill;
final _red = Plate.red.fill;
final _purple = Plate.purple.fill;
final _orange = Plate.orange.fill;
final _steel = Plate.steel.fill;
final _paper = Plate.white.fill;

/// Black rubber and cotton, light enough to show on a dark shelf.
final _black = _mix(Plate.steel.onFill, Colors.white, .17);
final _brown = _mix(_orange, Colors.black, .62);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Color _lit(Color c, double t) => _mix(c, Colors.white, t);
Color _dim(Color c, double t) => _mix(c, Colors.black, t);

Paint _flat(Color c) => Paint()..color = c;

Paint _pen(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Something round that stands upright, lit from the left.
Paint _round(Color c, double left, double right) =>
    Paint()
      ..shader = ui.Gradient.linear(
        Offset(left, 0),
        Offset(right, 0),
        [_dim(c, .08), _lit(c, .34), c, _dim(c, .3)],
        const [0, .24, .56, 1],
      );

RRect _box(double l, double t, double r, double b, [double radius = 3]) =>
    RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));

/// A soft shadow where it touches the shelf.
void _ground(Canvas canvas, double half) => canvas.drawOval(
  Rect.fromCenter(center: const Offset(32, 75.4), width: half * 2, height: 4),
  Paint()
    ..color = Colors.black.withValues(alpha: .3)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
);

/// The club's mark: a little plate.
void _mark(Canvas canvas, Offset c, double r, Color color, Color on) {
  canvas
    ..drawCircle(c, r, _flat(color))
    ..drawCircle(c, r * .68, _pen(on.withValues(alpha: .55), r * .13))
    ..drawCircle(c, r * .24, _flat(on));
}

// Bottles ---------------------------------------------------------------------

/// A bottle with sloping shoulders.
Path _bottle({
  required double half,
  required double top,
  required double shoulder,
  required double neck,
}) => Path()
  ..moveTo(32 - neck, top)
  ..lineTo(32 + neck, top)
  ..cubicTo(
    32 + neck,
    top + (shoulder - top) * .6,
    32 + half,
    top + (shoulder - top) * .5,
    32 + half,
    shoulder,
  )
  ..lineTo(32 + half, 71)
  ..quadraticBezierTo(32 + half, 75, 32 + half - 4, 75)
  ..lineTo(32 - half + 4, 75)
  ..quadraticBezierTo(32 - half, 75, 32 - half, 71)
  ..lineTo(32 - half, shoulder)
  ..cubicTo(
    32 - half,
    top + (shoulder - top) * .5,
    32 - neck,
    top + (shoulder - top) * .6,
    32 - neck,
    top,
  )
  ..close();

void _cap(Canvas canvas, double half, double top, double bottom, Color c) {
  canvas.drawRRect(
    _box(32 - half, top, 32 + half, bottom, 2),
    _round(c, 32 - half, 32 + half),
  );
  for (var x = 32 - half + 2.2; x < 32 + half - 1; x += 2.4) {
    canvas.drawLine(
      Offset(x, top + 2),
      Offset(x, bottom - 1.4),
      _pen(Colors.black.withValues(alpha: .18), .7),
    );
  }
}

void _plasticBottle(Canvas canvas, Color liquid, Color label, Color cap) {
  _ground(canvas, 15);
  final body = _bottle(half: 13, top: 14, shoulder: 27, neck: 5);
  canvas.drawPath(body, _round(_lit(liquid, .1), 19, 45));
  canvas.save();
  canvas.clipPath(body);
  canvas.drawRect(const Rect.fromLTRB(19, 36, 45, 56), _round(label, 19, 45));
  // Ribs in the plastic.
  for (final y in const [31.0, 61.0, 66.0]) {
    canvas.drawLine(
      Offset(19, y),
      Offset(45, y),
      _pen(Colors.black.withValues(alpha: .1), 1.1),
    );
  }
  canvas.restore();
  canvas.drawLine(
    const Offset(23.4, 27),
    const Offset(23.4, 70),
    _pen(Colors.white.withValues(alpha: .5), 1.8),
  );
  _cap(canvas, 6, 6, 14, cap);
}

void _water(Canvas canvas) {
  _plasticBottle(canvas, _mix(_blue, Colors.white, .68), _blue, _blue);
  // A drop on the label.
  canvas.drawPath(
    Path()
      ..moveTo(32, 39.5)
      ..cubicTo(36, 44.5, 37, 46.5, 37, 48)
      ..arcToPoint(const Offset(27, 48), radius: const Radius.circular(5))
      ..cubicTo(27, 46.5, 28, 44.5, 32, 39.5)
      ..close(),
    _flat(_paper),
  );
}

void _electrolyte(Canvas canvas) {
  _plasticBottle(canvas, _mix(_orange, _yellow, .45), _black, _black);
  canvas.drawPath(
    Path()
      ..moveTo(34, 38.5)
      ..lineTo(27.5, 47)
      ..lineTo(31.5, 47)
      ..lineTo(29.8, 53.5)
      ..lineTo(36.6, 44.6)
      ..lineTo(32.4, 44.6)
      ..close(),
    _flat(_yellow),
  );
}

void _coldBrew(Canvas canvas) {
  _ground(canvas, 14);
  final glass = _bottle(half: 12.5, top: 20, shoulder: 35, neck: 5.5);
  canvas
    ..drawPath(glass, _round(_mix(_brown, Colors.black, .2), 19.5, 44.5))
    ..drawRRect(_box(21, 43, 43, 63, 2), _round(_paper, 21, 43));
  _mark(canvas, const Offset(32, 53), 6, _brown, _paper);
  canvas.drawLine(
    const Offset(23.6, 35),
    const Offset(23.6, 41),
    _pen(Colors.white.withValues(alpha: .5), 1.8),
  );
  _cap(canvas, 6.4, 13, 20, _black);
}

/// A shaker with what is in it showing through the wall.
void _shaker(Canvas canvas, Color drink, Color badge) {
  _ground(canvas, 15);
  final cup = Path()
    ..moveTo(17, 25)
    ..lineTo(47, 25)
    ..lineTo(44, 71)
    ..quadraticBezierTo(43.7, 75, 39.5, 75)
    ..lineTo(24.5, 75)
    ..quadraticBezierTo(20.3, 75, 20, 71)
    ..close();
  canvas.drawPath(cup, _round(_mix(_steel, Colors.white, .62), 17, 47));
  canvas.save();
  canvas.clipPath(cup);
  canvas.drawRect(const Rect.fromLTRB(16, 33, 48, 76), _round(drink, 18, 46));
  canvas.drawRect(const Rect.fromLTRB(16, 33, 48, 35), _flat(_lit(drink, .35)));
  canvas.restore();
  // Measuring lines.
  for (final (y, w) in const [(44.0, 5.0), (51.0, 3.5), (58.0, 5.0)]) {
    canvas.drawLine(
      Offset(42.6 - w, y),
      Offset(42.6, y),
      _pen(Colors.white.withValues(alpha: .7), 1.1),
    );
  }
  _mark(canvas, const Offset(29.5, 53), 7.4, badge, _paper);
  // Lid, spout and the loop to carry it by.
  canvas
    ..drawArc(
      const Rect.fromLTRB(24, 5, 40, 21),
      math.pi * 1.06,
      math.pi * .78,
      false,
      _pen(_black, 2.6),
    )
    ..drawRRect(_box(36, 9, 44, 18, 2), _round(badge, 36, 44))
    ..drawRRect(_box(15.5, 16, 48.5, 27, 3), _round(_black, 15, 49));
}

void _shake(Canvas canvas) =>
    _shaker(canvas, _mix(_orange, Colors.white, .58), _red);

void _veganShake(Canvas canvas) =>
    _shaker(canvas, _mix(_green, Colors.white, .5), _green);

void _chalk(Canvas canvas) {
  _ground(canvas, 12);
  final body = _bottle(half: 11, top: 27, shoulder: 37, neck: 6);
  canvas
    ..drawPath(body, _round(_paper, 21, 43))
    ..drawRect(const Rect.fromLTRB(21, 45, 43, 64), _round(_blue, 21, 43));
  _mark(canvas, const Offset(32, 54.5), 6, _paper, _blue);
  canvas.drawPath(
    Path()
      ..moveTo(26, 27)
      ..lineTo(38, 27)
      ..lineTo(36, 18)
      ..lineTo(28, 18)
      ..close(),
    _round(_black, 26, 38),
  );
}

void drawAnyDrink(Canvas canvas) {
  _plasticBottle(canvas, _mix(_steel, Colors.white, .5), _steel, _black);
  _mark(canvas, const Offset(32, 46), 6.4, _paper, _steel);
}

// Food ------------------------------------------------------------------------

void _bar(Canvas canvas) {
  _ground(canvas, 15);
  canvas.save();
  canvas.translate(32, 75);
  canvas.rotate(.13);
  canvas.translate(-32, -75);
  final wrap = Path()..moveTo(20, 14);
  for (var x = 20.0; x < 44; x += 4) {
    wrap
      ..lineTo(x + 2, 11)
      ..lineTo(x + 4, 14);
  }
  wrap.lineTo(44, 74);
  for (var x = 44.0; x > 20; x -= 4) {
    wrap
      ..lineTo(x - 2, 77)
      ..lineTo(x - 4, 74);
  }
  wrap.close();
  canvas.drawPath(wrap, _round(_red, 20, 44));
  // Crimped ends.
  for (final y in const [17.0, 19.6, 68.6, 71.2]) {
    canvas.drawLine(
      Offset(20.6, y),
      Offset(43.4, y),
      _pen(Colors.black.withValues(alpha: .16), 1),
    );
  }
  canvas.drawRRect(_box(23.5, 27, 40.5, 60, 2.5), _flat(_paper));
  _mark(canvas, const Offset(32, 36.5), 5.6, _red, _paper);
  for (final (i, w) in const [11.0, 11.0, 7.0].indexed) {
    canvas.drawLine(
      Offset(26.5, 47.5 + i * 4.2),
      Offset(26.5 + w, 47.5 + i * 4.2),
      _pen(_dim(_steel, .2), 1.7),
    );
  }
  canvas.restore();
}

void _banana(Canvas canvas) {
  _ground(canvas, 22);
  final tip = _mix(_brown, Colors.black, .2);

  /// One banana, hanging down from the stem in a curve.
  void one(double turn, Color color) {
    canvas.save();
    canvas.translate(21, 27);
    canvas.rotate(turn);
    final skin = Path()
      ..moveTo(-3, 0)
      ..cubicTo(-4, 24, 8, 42, 34, 43)
      ..cubicTo(38, 42, 39, 38, 36, 36)
      ..cubicTo(20, 32, 9, 20, 4, 0)
      ..close();
    canvas.drawPath(
      skin,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(24, 10),
          const Offset(4, 38),
          [_lit(color, .25), color, _dim(color, .2)],
          const [0, .5, 1],
        ),
    );
    canvas
      ..drawPath(
        Path()
          ..moveTo(1, 4)
          ..cubicTo(4, 24, 16, 36, 34, 39.5),
        _pen(_dim(color, .17), 1.1),
      )
      ..drawCircle(const Offset(36.4, 39.6), 2.5, _flat(tip));
    canvas.restore();
  }

  one(.2, _dim(_yellow, .12));
  one(-.1, _dim(_yellow, .04));
  one(-.42, _lit(_yellow, .06));
  canvas
    ..drawLine(const Offset(21, 19), const Offset(21.4, 28), _pen(_brown, 6))
    ..drawLine(
      const Offset(20, 19),
      const Offset(20.2, 27),
      _pen(_lit(_brown, .2), 1.6),
    );
}

/// A pouch that stands by itself, with a tear strip on top.
void _pouch(Canvas canvas, Color color) {
  _ground(canvas, 21);
  final bag = Path()
    ..moveTo(15, 18)
    ..lineTo(49, 18)
    ..cubicTo(48, 38, 52, 58, 53, 71)
    ..quadraticBezierTo(53, 75, 48, 75)
    ..lineTo(16, 75)
    ..quadraticBezierTo(11, 75, 11, 71)
    ..cubicTo(12, 58, 16, 38, 15, 18)
    ..close();
  canvas
    ..drawPath(bag, _round(color, 11, 53))
    ..drawRRect(_box(14, 12, 50, 20, 2), _round(_dim(color, .12), 14, 50))
    ..drawLine(
      const Offset(28, 16),
      const Offset(36, 16),
      _pen(Colors.black.withValues(alpha: .4), 2.4),
    );
}

void _trailMix(Canvas canvas) {
  _pouch(canvas, _green);
  canvas.drawRRect(_box(20, 27, 44, 36, 2), _flat(_paper));
  canvas.drawLine(
    const Offset(24, 31.5),
    const Offset(40, 31.5),
    _pen(_green, 2.6),
  );
  // The window shows what is inside.
  const window = Rect.fromLTRB(20, 42, 44, 66);
  canvas.save();
  canvas.clipPath(Path()..addOval(window));
  canvas.drawRect(window, _flat(_mix(_brown, Colors.black, .35)));
  final nuts = [
    _mix(_orange, Colors.white, .45),
    _mix(_orange, _brown, .5),
    _purple,
    _mix(_yellow, Colors.white, .35),
  ];
  for (var i = 0; i < 25; i++) {
    final row = i ~/ 5;
    canvas.save();
    canvas.translate(
      20.5 + (i % 5) * 5.4 + (row.isOdd ? 2.4 : 0),
      44 + row * 5,
    );
    canvas.rotate(i * 1.9);
    canvas.drawOval(
      const Rect.fromLTRB(-3.5, -2.4, 3.5, 2.4),
      _flat(nuts[(i * 3 + row) % nuts.length]),
    );
    canvas.restore();
  }
  canvas.restore();
  canvas.drawOval(window, _pen(_paper, 1.6));
}

void drawAnySnack(Canvas canvas) {
  _pouch(canvas, _steel);
  _mark(canvas, const Offset(32, 47), 10, _paper, _steel);
}

// Tubs ------------------------------------------------------------------------

void _tub(
  Canvas canvas, {
  required double half,
  required double top,
  required Color body,
  required Color band,
  required Color lid,
}) {
  _ground(canvas, half + 2);
  final l = 32 - half;
  final r = 32 + half;
  canvas.drawRRect(_box(l, top + 8, r, 75, 5), _round(body, l, r));
  final high = 75 - top;
  canvas
    ..drawRect(
      Rect.fromLTRB(l, top + high * .33, r, top + high * .83),
      _round(band, l, r),
    )
    ..drawRRect(
      _box(l - 1.5, top, r + 1.5, top + 11, 3.5),
      _round(lid, l - 1.5, r + 1.5),
    );
  for (var x = l + 1.5; x < r; x += 3.2) {
    canvas.drawLine(
      Offset(x, top + 3),
      Offset(x, top + 9),
      _pen(Colors.black.withValues(alpha: .2), .9),
    );
  }
  canvas.drawLine(
    Offset(l, top + 11.5),
    Offset(r, top + 11.5),
    _pen(Colors.black.withValues(alpha: .18), 1.2),
  );
}

void _wheyTub(Canvas canvas) {
  _tub(canvas, half: 23, top: 15, body: _black, band: _red, lid: _black);
  _mark(canvas, const Offset(32, 50.5), 12, _paper, _red);
}

void _creatine(Canvas canvas) {
  _tub(canvas, half: 16, top: 29, body: _paper, band: _purple, lid: _black);
  _mark(canvas, const Offset(32, 56.5), 7.6, _paper, _purple);
}

void drawAnyTub(Canvas canvas) {
  _tub(canvas, half: 18, top: 24, body: _paper, band: _steel, lid: _black);
  _mark(canvas, const Offset(32, 53), 8.4, _paper, _steel);
}

// Gear ------------------------------------------------------------------------

/// A strip of webbing rolled up, seen from the side.
void _roll(Canvas canvas, Offset c, double r, Color color) {
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = ui.Gradient.radial(
        c - Offset(r * .35, r * .4),
        r * 1.6,
        [_lit(color, .28), color, _dim(color, .3)],
        const [0, .5, 1],
      ),
  );
  final turns = Path();
  for (var i = 0; i <= 90; i++) {
    final a = i / 90 * math.pi * 2 * 3.4;
    final at = c + Offset.fromDirection(a, r * (.16 + .74 * i / 90));
    i == 0 ? turns.moveTo(at.dx, at.dy) : turns.lineTo(at.dx, at.dy);
  }
  canvas.drawPath(turns, _pen(Colors.black.withValues(alpha: .32), 1.3));
}

void _straps(Canvas canvas) {
  _ground(canvas, 26);
  void one(double x, double y, double r, double tail) {
    final end = Offset(x + tail, y + r - 3.4);
    canvas.drawLine(
      Offset(x, y + r - 3.4),
      end,
      Paint()
        ..color = _dim(_black, .1)
        ..strokeWidth = 7,
    );
    for (var s = x + r * .4; s < x + tail - 2; s += 4) {
      canvas.drawLine(
        Offset(s, end.dy),
        Offset(s + 2, end.dy),
        _pen(_yellow, 1.3),
      );
    }
    _roll(canvas, Offset(x, y), r, _black);
    canvas.drawCircle(
      Offset(x, y),
      r - 1.4,
      _pen(_yellow.withValues(alpha: .75), 1),
    );
  }

  one(33, 44, 13, 21);
  one(21, 60.5, 14.5, 33);
}

void _wraps(Canvas canvas) {
  _ground(canvas, 24);
  _roll(canvas, const Offset(32, 41), 13, _dim(_red, .08));
  for (final x in const [18.5, 45.5]) {
    _roll(canvas, Offset(x, 62), 13, _red);
  }
}

void _belt(Canvas canvas) {
  _ground(canvas, 28);
  final leather = _mix(_brown, _orange, .16);
  const top = Rect.fromLTRB(4, 35, 60, 53);
  // The inside of the coil, then its front.
  canvas
    ..drawOval(top, _flat(_dim(leather, .5)))
    ..drawOval(
      top.deflate(4).shift(const Offset(0, 1)),
      _flat(_dim(leather, .74)),
    );
  final front = Path()
    ..moveTo(4, 44)
    ..arcTo(top, math.pi, -math.pi, false)
    ..lineTo(60, 64)
    ..arcTo(top.shift(const Offset(0, 21)), 0, math.pi, false)
    ..close();
  canvas.drawPath(front, _round(leather, 4, 60));
  for (final dy in const [3.6, 17.6]) {
    canvas.drawArc(
      top.shift(Offset(0, dy)),
      math.pi * .97,
      -math.pi * .94,
      false,
      _pen(_mix(leather, _yellow, .55), 1),
    );
  }
  // Two prongs in a steel buckle.
  final steel = _round(_lit(_steel, .15), 22, 42);
  canvas
    ..drawRRect(
      _box(23, 53, 41, 74.5, 3.5),
      _pen(_steel, 3.2)..shader = steel.shader,
    )
    ..drawLine(
      const Offset(24, 60),
      const Offset(37, 60),
      _pen(_lit(_steel, .3), 2.2),
    )
    ..drawLine(
      const Offset(24, 67.5),
      const Offset(37, 67.5),
      _pen(_lit(_steel, .3), 2.2),
    );
}

void drawAnyBox(Canvas canvas) {
  _ground(canvas, 23);
  final card = _mix(_mix(_orange, _yellow, .5), _steel, .5);
  canvas
    ..drawRRect(_box(11, 33, 53, 75, 3), _round(card, 11, 53))
    ..drawRect(const Rect.fromLTRB(11, 33, 53, 42), _flat(_lit(card, .22)))
    ..drawRect(
      const Rect.fromLTRB(28, 33, 36, 52),
      _flat(_paper.withValues(alpha: .75)),
    );
  _mark(canvas, const Offset(44, 64), 5.4, _dim(card, .35), card);
}

// Wear ------------------------------------------------------------------------

void _shirt(Canvas canvas, Color color, Color badge) {
  _ground(canvas, 20);
  final cut = Path()
    ..moveTo(23, 19)
    ..quadraticBezierTo(32, 27, 41, 19)
    ..lineTo(49, 22)
    ..lineTo(62, 37)
    ..lineTo(53, 46)
    ..lineTo(48, 41)
    ..lineTo(49, 73)
    ..quadraticBezierTo(32, 76.5, 15, 73)
    ..lineTo(16, 41)
    ..lineTo(11, 46)
    ..lineTo(2, 37)
    ..lineTo(15, 22)
    ..close();
  canvas
    ..drawPath(
      cut,
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(10, 20),
          const Offset(54, 76),
          [_lit(color, .2), color, _dim(color, .2)],
          const [0, .5, 1],
        ),
    )
    ..drawPath(
      Path()
        ..moveTo(23, 19)
        ..quadraticBezierTo(32, 27, 41, 19),
      _pen(_lit(color, .3), 2.2),
    );
  for (final (a, b) in const [
    (Offset(16, 41), Offset(18, 33)),
    (Offset(48, 41), Offset(46, 33)),
  ]) {
    canvas.drawLine(a, b, _pen(Colors.black.withValues(alpha: .25), 1.3));
  }
  _mark(canvas, const Offset(32, 47), 9.5, badge, color);
}

void _tee(Canvas canvas) => _shirt(canvas, _black, _yellow);

void drawAnyShirt(Canvas canvas) => _shirt(canvas, _steel, _paper);

void _towel(Canvas canvas) {
  _ground(canvas, 26);
  for (final (i, color) in [_paper, _lit(_steel, .45), _paper].indexed) {
    final bottom = 75.0 - i * 13;
    final fold = _box(6 + i * .8, bottom - 13.6, 58 - i * .8, bottom, 6.5);
    canvas
      ..drawRRect(
        fold,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, bottom - 13.6),
            Offset(0, bottom),
            [_lit(color, .5), color, _dim(color, .2)],
            const [0, .55, 1],
          ),
      )
      ..drawLine(
        Offset(13, bottom - 4.6),
        Offset(54 - i * .8, bottom - 4.6),
        _pen(Colors.black.withValues(alpha: .1), 1),
      );
    if (i == 1) continue;
    canvas.save();
    canvas.clipRRect(fold);
    canvas.drawRect(Rect.fromLTRB(42, bottom - 14, 47, bottom), _flat(_yellow));
    canvas.restore();
  }
}
