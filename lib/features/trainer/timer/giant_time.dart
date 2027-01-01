import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'interval_plan.dart';

/// Seconds that can be read from the far end of a room. The digits are as tall
/// as the space allows. Long times get narrower digits, not smaller ones.
///
/// The last three seconds hit one by one.
class GiantTime extends StatelessWidget {
  const GiantTime({
    super.key,
    required this.seconds,
    required this.color,
    this.counts = true,
  });

  final int seconds;
  final Color color;

  /// Whether it is running. A paused number holds still.
  final bool counts;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: LayoutBuilder(
      builder: (context, box) {
        final text = clockText(seconds);
        final style = _fit(
          // Nines are as wide as it gets, so the size never jumps.
          text.replaceAll(RegExp('[0-9]'), '9'),
          box.maxWidth,
          box.maxHeight,
        );
        final close = seconds <= 3 && counts && !Motion.reduced(context);
        return Semantics(
          label: '$text ${seconds < 60 ? 'seconds' : 'minutes'} left',
          excludeSemantics: true,
          child: Center(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(close ? seconds : null),
              tween: Tween(begin: close ? 1.28 : 1, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, v, child) =>
                  Transform.scale(scale: v, child: child),
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.visible,
                style: style.tint(color),
              ),
            ),
          ),
        );
      },
    ),
  );

  static final Map<(String, double, double), TextStyle> _fits = {};

  static double _width(String text, TextStyle style) {
    final p = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    final width = p.width;
    p.dispose();
    return width;
  }

  /// The heaviest digits that fit [room] and [height].
  static TextStyle _fit(String widest, double room, double height) =>
      _fits.putIfAbsent((widest, room, height), () {
        if (room <= 0 || height <= 0) return KType.hero;
        // Digits are about 0.72 of the font size tall.
        final base = KType.hero
            .size(height * 1.14)
            .tabular
            .weight(840)
            .copyWith(letterSpacing: -height * .012);
        final narrow = _width(widest, base.wide(62));
        if (narrow > room) {
          return base.size(height * 1.14 * room / narrow).wide(62);
        }
        var low = 62.0;
        var high = 125.0;
        for (var i = 0; i < 7; i++) {
          final mid = (low + high) / 2;
          _width(widest, base.wide(mid)) <= room ? low = mid : high = mid;
        }
        return base.wide(low);
      });
}

/// A plate that empties like a clock as time runs out.
class DrainPainter extends CustomPainter {
  DrainPainter({
    required Listenable repaint,
    required this.share,
    required this.plate,
    required this.track,
  }) : super(repaint: repaint);

  /// Share of the time that is left, read while painting.
  final double Function() share;
  final Color plate;

  /// The well it leaves behind.
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final left = share();
    canvas.drawCircle(c, r, Paint()..color = track);
    if (left <= 0) return;
    final disc = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    if (left < 1) {
      final sweep = left * 2 * math.pi;
      canvas.clipPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..arcTo(
            Rect.fromCircle(center: c, radius: r * 1.5),
            -math.pi / 2 + (2 * math.pi - sweep),
            sweep,
            false,
          )
          ..close(),
      );
    }
    final dark = Color.lerp(plate, Colors.black, .2)!;
    final light = Color.lerp(plate, Colors.white, .16)!;
    canvas
      ..drawCircle(c, r, Paint()..color = plate)
      // The raised lip of a plate, lit from the upper left.
      ..drawCircle(
        c,
        r * .955,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .09
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [light, plate, dark],
          ).createShader(disc),
      )
      ..drawCircle(
        c,
        r * .9,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1, r * .01)
          ..color = dark.withValues(alpha: .7),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(DrainPainter old) =>
      old.plate != plate || old.track != track;
}
