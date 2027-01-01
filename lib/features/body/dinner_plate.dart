import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../domain/nutrition.dart';

/// How full each part of a dinner plate's rim is, as a share of the target.
typedef RimShares = ({double protein, double carbs, double fat});

/// The shares of [eaten] in [target]. Nothing is full when there is no target.
RimShares rimShares(Macros eaten, Macros target) {
  double of(double a, double b) => b <= 0 ? 0 : a / b;
  return (
    protein: of(eaten.protein, target.protein),
    carbs: of(eaten.carbs, target.carbs),
    fat: of(eaten.fat, target.fat),
  );
}

/// A plate is a plate. The white rim takes on the member's colour as they eat:
/// one arc for protein, one for carbs, one for fat. A day that is complete
/// looks like a loaded bumper plate.
///
/// The arcs grow with weight behind them whenever [shares] change.
class DinnerPlate extends StatelessWidget {
  const DinnerPlate({
    super.key,
    required this.shares,
    required this.size,
    this.words = const [],
    this.turn = 0,
    this.delay = Duration.zero,
    this.growIn = true,
    this.carried = false,
    this.child,
  });

  final RimShares shares;
  final double size;

  /// Lettering on the rim: protein, carbs, fat. Leave it out on small plates.
  final List<String> words;

  /// Rotation in turns. The middle stays upright while the plate rolls.
  final double turn;
  final Duration delay;

  /// Whether the arcs start empty the first time the plate appears.
  final bool growIn;

  /// This is the one plate that is carried from screen to screen.
  final bool carried;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    Widget grow(int i, double to, Widget Function(double v) next) =>
        SpringBuilder(
          from: growIn ? 0 : null,
          to: to,
          mass: Mass.kg25,
          delay: delay + Duration(milliseconds: 90 * i),
          builder: (_, v, _) => next(v),
        );
    Widget plate(List<double> fills) => CustomPaint(
      painter: DinnerPlatePainter(
        fills: fills,
        words: words,
        turn: turn,
        fill: k.accent,
        onFill: k.onAccent,
      ),
      child: SizedBox.expand(
        child: child == null ? null : Center(child: child),
      ),
    );
    // The springs sit outside the hero. It rebuilds its child after a flight,
    // and the arcs should not start over.
    return SizedBox.square(
      dimension: size,
      child: grow(
        0,
        shares.protein,
        (protein) => grow(
          1,
          shares.carbs,
          (carbs) => grow(
            2,
            shares.fat,
            (fat) => HeroMode(
              enabled: carried,
              child: Hero(
                tag: DinnerPlate,
                flightShuttleBuilder: _carry,
                child: plate([protein, carbs, fat]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// In the air it looks the way it left: same rim, nothing written on it.
  static Widget _carry(
    BuildContext _,
    Animation<double> _,
    HeroFlightDirection _,
    BuildContext from,
    BuildContext _,
  ) => CustomPaint(
    painter: switch (from.widget) {
      Hero(child: CustomPaint(:final DinnerPlatePainter painter)) =>
        painter.blank,
      _ => null,
    },
    child: const SizedBox.expand(),
  );
}

/// Paints porcelain, the three tracks on its rim, and how full they are.
class DinnerPlatePainter extends CustomPainter {
  DinnerPlatePainter({
    required this.fills,
    required this.fill,
    required this.onFill,
    this.words = const [],
    this.turn = 0,
  });

  final List<double> fills;
  final List<String> words;
  final double turn;
  final Color fill;
  final Color onFill;

  /// The same plate without lettering.
  DinnerPlatePainter get blank =>
      DinnerPlatePainter(fills: fills, fill: fill, onFill: onFill, turn: turn);

  /// Middle of the rim and its width, as a share of the plate's radius.
  static const _rim = .845;
  static const _band = .205;
  static const _gap = .05;

  /// Radius of the flat middle, where food and numbers go.
  static const wellShare = .7;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    if (r <= 0) return;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    _porcelain(canvas, r);

    // Each part of the rim, clockwise from the top.
    final rim = r * _rim;
    final band = r * _band;
    final cap = band / 2 / rim;
    final inset = cap + _gap / 2 / _rim;
    const part = 2 * math.pi / 3;
    final sweep = part - inset * 2;
    final box = Rect.fromCircle(center: Offset.zero, radius: rim);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(Plate.white.fill, Plate.steel.fill, .36)!;
    final glaze = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band
      ..strokeCap = StrokeCap.round
      ..color = fill;

    canvas.rotate(turn * 2 * math.pi);
    for (var i = 0; i < fills.length; i++) {
      final from = -math.pi / 2 + i * part + inset;
      canvas.drawArc(box, from, sweep, false, track);
      final done = fills[i].clamp(0.0, 1.0) * sweep;
      if (fills[i] > .004) canvas.drawArc(box, from, done, false, glaze);
      if (i >= words.length) continue;
      final style = KType.make(r * .104, weight: 720, width: 116, height: 1);
      final middle = from + sweep / 2 + math.pi / 2;
      _rimText(
        canvas,
        words[i],
        style.tint(Plate.white.onFill.withValues(alpha: .7)),
        rim,
        middle,
      );
      if (fills[i] <= .004) continue;
      // Letters turn light as the colour passes under them.
      canvas.save();
      canvas.clipPath(_covered(rim, band, from, done));
      _rimText(canvas, words[i], style.tint(onFill), rim, middle);
      canvas.restore();
    }
    canvas.restore();
  }

  void _porcelain(Canvas canvas, double r) {
    final disc = Rect.fromCircle(center: Offset.zero, radius: r);
    final base = Plate.white.fill;
    final shade = Color.lerp(base, Plate.steel.fill, .5)!;
    Paint lit(Rect box, List<Color> colors, [List<double>? stops]) => Paint()
      ..shader = ui.Gradient.linear(
        box.topLeft,
        box.bottomRight,
        colors,
        stops,
      );

    canvas.drawCircle(
      Offset.zero,
      r,
      lit(disc, [Colors.white, base, shade], [0, .5, 1]),
    );
    canvas.drawCircle(Offset.zero, r * .972, Paint()..color = base);
    // The well sinks in: dark where the rim throws its shadow, light opposite.
    final well = Rect.fromCircle(
      center: Offset.zero,
      radius: r * (wellShare + .022),
    );
    canvas.drawCircle(
      Offset.zero,
      r * (wellShare + .022),
      lit(well, [shade, base, Colors.white], [.1, .5, .9]),
    );
    canvas.drawCircle(
      Offset.zero,
      r * wellShare,
      lit(well, [Color.lerp(base, shade, .22)!, Colors.white], [0, .8]),
    );
  }

  /// The filled part of a track, with its round ends.
  Path _covered(double rim, double band, double from, double sweep) {
    final outer = Rect.fromCircle(center: Offset.zero, radius: rim + band / 2);
    final inner = Rect.fromCircle(center: Offset.zero, radius: rim - band / 2);
    return Path()
      ..arcTo(outer, from, math.max(sweep, .001), true)
      ..arcTo(inner, from + sweep, -math.max(sweep, .001), false)
      ..close()
      ..addOval(
        Rect.fromCircle(
          center: Offset.fromDirection(from, rim),
          radius: band / 2,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset.fromDirection(from + sweep, rim),
          radius: band / 2,
        ),
      );
  }

  /// Sets [text] along the rim, centred on [angle] (clockwise from the top).
  /// Words on the lower half stand the other way up, so they can be read.
  void _rimText(
    Canvas canvas,
    String text,
    TextStyle style,
    double radius,
    double angle,
  ) {
    final low = math.cos(angle) < -.2;
    final glyphs = [
      for (final c in text.characters)
        TextPainter(
          text: TextSpan(text: c, style: style),
          textDirection: TextDirection.ltr,
        )..layout(),
    ];
    final total = glyphs.fold(0.0, (s, g) => s + g.width) / radius;
    var at = -total / 2;
    for (final g in glyphs) {
      final step = g.width / radius;
      canvas.save();
      canvas.rotate(
        low ? angle + math.pi - (at + step / 2) : angle + at + step / 2,
      );
      canvas.translate(0, low ? radius : -radius);
      g.paint(canvas, Offset(-g.width / 2, -g.height / 2));
      canvas.restore();
      at += step;
      g.dispose();
    }
  }

  @override
  bool shouldRepaint(DinnerPlatePainter old) =>
      old.turn != turn ||
      old.fill != fill ||
      old.onFill != onFill ||
      old.fills.length != fills.length ||
      [for (var i = 0; i < fills.length; i++) old.fills[i] != fills[i]]
          .contains(true) ||
      old.words.join() != words.join();
}

/// A fork or a knife in bare steel, with a knurled grip like a barbell's.
class Cutlery extends StatelessWidget {
  const Cutlery.fork({super.key, required this.height}) : knife = false;
  const Cutlery.knife({super.key, required this.height}) : knife = true;

  final bool knife;
  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(height * .13, height),
    painter: _CutleryPainter(knife),
  );
}

class _CutleryPainter extends CustomPainter {
  const _CutleryPainter(this.knife);

  final bool knife;

  @override
  void paint(Canvas canvas, Size size) {
    // Drawn on a grid of 26 by 200.
    canvas.scale(size.width / 26, size.height / 200);
    final steel = Plate.steel.fill;
    final metal = Paint()
      ..shader = ui.Gradient.linear(
        const Offset(4, 0),
        const Offset(22, 0),
        [
          Color.lerp(steel, Colors.white, .72)!,
          steel,
          Color.lerp(steel, Colors.black, .42)!,
        ],
        const [0, .5, 1],
      );
    final head = knife ? _blade() : _tines();
    canvas.drawPath(head, metal);

    final grip = RRect.fromLTRBR(7.6, 108, 18.4, 199, const Radius.circular(5));
    canvas.drawRRect(grip, metal);
    canvas.drawRect(const Rect.fromLTRB(6.6, 104, 19.4, 109), metal);
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(7.6, 118, 18.4, 186));
    final cut = Paint()
      ..color = Colors.black.withValues(alpha: .34)
      ..strokeWidth = .9;
    for (var y = 104.0; y < 190; y += 3.6) {
      canvas.drawLine(Offset(7, y), Offset(19, y + 12), cut);
      canvas.drawLine(Offset(19, y), Offset(7, y + 12), cut);
    }
    canvas.restore();
  }

  Path _tines() {
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final x = 2.6 + i * 5.8;
      path.addRRect(
        RRect.fromLTRBR(x, 2, x + 3.4, 52, const Radius.circular(1.7)),
      );
    }
    path
      ..moveTo(2.6, 42)
      ..lineTo(23.4, 42)
      ..cubicTo(23.4, 62, 16.4, 62, 15.6, 78)
      ..lineTo(15.6, 106)
      ..lineTo(10.4, 106)
      ..lineTo(10.4, 78)
      ..cubicTo(9.6, 62, 2.6, 62, 2.6, 42)
      ..close();
    return path;
  }

  Path _blade() => Path()
    ..moveTo(19, 2)
    ..cubicTo(8, 8, 5, 34, 5.4, 92)
    ..lineTo(9.6, 97)
    ..lineTo(9.6, 106)
    ..lineTo(16.4, 106)
    ..lineTo(19, 97)
    ..close();

  @override
  bool shouldRepaint(_CutleryPainter old) => old.knife != knife;
}
