import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The spots of a class as plates on a bar: one plate for everybody who is
/// booked, an empty place for every spot that is left. Add someone and another
/// plate slides on. People in line wait behind the collar.
class SpotBar extends StatelessWidget {
  const SpotBar({
    super.key,
    required this.booked,
    required this.capacity,
    required this.waiting,
    this.height = 34,
  });

  final int booked;
  final int capacity;
  final int waiting;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: [
        '$booked of $capacity spots are taken',
        if (waiting > 0) '$waiting in line',
      ].join(', '),
      child: RepaintBoundary(
        child: SpringBuilder(
          from: 0,
          to: booked.toDouble(),
          mass: Mass.kg25,
          delay: const Duration(milliseconds: 180),
          builder: (context, on, _) => SpringBuilder(
            to: waiting.toDouble(),
            mass: Mass.kg15,
            builder: (context, line, _) => CustomPaint(
              size: Size(double.infinity, height),
              painter: _SpotPainter(
                on: on,
                capacity: math.max(capacity, booked),
                line: line,
                plate: k.accent,
                edge: Color.lerp(k.accent, k.ink, .28)!,
                empty: k.isDark ? Color.lerp(k.raised, k.ink, .1)! : k.sunken,
                waiting: k.faint,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpotPainter extends CustomPainter {
  const _SpotPainter({
    required this.on,
    required this.capacity,
    required this.line,
    required this.plate,
    required this.edge,
    required this.empty,
    required this.waiting,
  });

  /// How many plates are on the bar. In between, one is still sliding on.
  final double on;
  final int capacity;
  final double line;
  final Color plate;
  final Color edge;
  final Color empty;
  final Color waiting;

  static const _most = 16.0;
  static const _inside = 7.0;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    final steel = Plate.steel.fill;
    // Places for the class, the collar, and a few for the line behind it.
    final behind = line.clamp(0.0, 4.0);
    final step = math.min(
      _most,
      (size.width - _inside * 2 - 14) / (capacity + 4),
    );
    final wide = step * .74;

    // The bar.
    final bar = Rect.fromLTWH(0, mid - h * .075, size.width, h * .15);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bar, Radius.circular(h * .075)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel, Colors.white, .55)!,
            steel,
            Color.lerp(steel, Colors.black, .35)!,
          ],
        ).createShader(bar),
    );
    // The stop on the inside, and the collar after the last place.
    final dark = Paint()..color = Color.lerp(steel, Colors.black, .45)!;
    void stop(double x) => canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, mid - h * .22, 4, h * .44),
        const Radius.circular(1.5),
      ),
      dark,
    );
    stop(0);

    Rect place(double i) => Rect.fromLTWH(_inside + step * i, 0, wide, h);
    final round = Radius.circular(wide * .36);

    for (var i = 0; i < capacity; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(place(i.toDouble()).deflate(1), round),
        Paint()..color = empty,
      );
    }
    final collar = _inside + step * capacity + 1;
    stop(collar);

    final full = on.floor().clamp(0, capacity);
    void disc(Rect r, Color color, Color shade, double alpha) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r, round),
        Paint()..color = color.withValues(alpha: alpha),
      );
      final x = r.left + r.width * .34;
      canvas.drawLine(
        Offset(x, r.top + 3),
        Offset(x, r.bottom - 3),
        Paint()
          ..color = shade.withValues(alpha: alpha * .8)
          ..strokeWidth = 1.2,
      );
    }

    for (var i = 0; i < full; i++) {
      disc(place(i.toDouble()), plate, edge, 1);
    }
    // The one that is on its way in from the end of the bar.
    final way = (on - full).clamp(0.0, 1.0);
    if (way > .01 && full < capacity) {
      final to = place(full.toDouble());
      final from = size.width + wide;
      disc(
        to.shift(Offset((from - to.left) * (1 - way) * (1 - way), 0)),
        plate,
        edge,
        (way * 3).clamp(0, 1),
      );
    }

    for (var i = 0; i < behind.ceil(); i++) {
      final there = (behind - i).clamp(0.0, 1.0);
      final tall = h * .62;
      disc(
        Rect.fromLTWH(collar + 9 + step * i, (h - tall) / 2, wide, tall),
        waiting,
        waiting,
        there,
      );
    }
  }

  @override
  bool shouldRepaint(_SpotPainter old) =>
      old.on != on ||
      old.capacity != capacity ||
      old.line != line ||
      old.plate != plate ||
      old.empty != empty;
}
