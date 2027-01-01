import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// How worn a machine is since its last service, as the gauge on a boiler: calm
/// on the left, then a warning, then too late.
///
/// The needle is heavy. Serviced machines let it swing back onto its pin.
class WearDial extends StatelessWidget {
  const WearDial({
    super.key,
    required this.wear,
    this.size = 44,
    this.onFloor = false,
    this.delay = Duration.zero,
    this.swingsIn = true,
    this.tag,
    this.child,
  });

  /// Share of the service interval that is used up.
  final double wear;
  final double size;

  /// Colours for the dark floor.
  final bool onFloor;
  final Duration delay;

  /// The needle comes up from its pin when the dial appears. Otherwise it is
  /// there already.
  final bool swingsIn;

  /// Carries the dial over to the dial with the same tag on the next screen.
  final String? tag;

  /// Sits in the gap at the bottom.
  final Widget? child;

  /// The end of the scale.
  static const full = 1.25;

  /// From here on it is time to plan the service.
  static const warnFrom = .8;

  @override
  Widget build(BuildContext context) {
    final face = _Face(
      wear: wear,
      onFloor: onFloor,
      from: swingsIn ? 0 : null,
      delay: delay,
    );
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: tag == null
                ? face
                : Hero(
                    tag: 'dial-$tag',
                    // The needle keeps its place on the way.
                    flightShuttleBuilder: (_, _, _, _, _) =>
                        _Face(wear: wear, onFloor: onFloor),
                    child: face,
                  ),
          ),
          if (child != null)
            Positioned(
              left: size * .2,
              right: size * .2,
              bottom: 0,
              child: child!,
            ),
        ],
      ),
    );
  }
}

/// The scale and the needle, as big as there is room.
class _Face extends StatelessWidget {
  const _Face({
    required this.wear,
    required this.onFloor,
    this.from,
    this.delay = Duration.zero,
  });

  final double wear;
  final bool onFloor;
  final double? from;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return RepaintBoundary(
      child: SpringBuilder(
        from: from,
        to: wear.clamp(0, WearDial.full),
        mass: Mass.kg25,
        delay: delay,
        builder: (context, v, _) => CustomPaint(
          size: Size.infinite,
          painter: DialPainter(
            // It can't go below zero: it bounces off the pin.
            value: v < 0 ? -v * .6 : math.min(v, WearDial.full),
            ground: onFloor ? k.floor : k.surface,
            ink: onFloor ? k.onFloor : k.ink,
            track: onFloor ? k.onFloor.withValues(alpha: .2) : k.sunken,
            calm: onFloor ? k.onFloorMuted : k.faint,
            warn: onFloor ? Plate.yellow.inkOnDark : k.warn,
            bad: onFloor ? Plate.red.inkOnDark : k.bad,
          ),
        ),
      ),
    );
  }
}

class DialPainter extends CustomPainter {
  const DialPainter({
    required this.value,
    required this.ground,
    required this.ink,
    required this.track,
    required this.calm,
    required this.warn,
    required this.bad,
  });

  final double value;

  /// What the dial lies on.
  final Color ground;
  final Color ink;
  final Color track;
  final Color calm;
  final Color warn;
  final Color bad;

  static const _start = math.pi * .75;
  static const _sweep = math.pi * 1.5;

  static double angleOf(double v) => _start + _sweep * v / WearDial.full;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    final small = r < 32;
    final width = r * (small ? .2 : .085);
    final ring = Rect.fromCircle(center: c, radius: r - width / 2);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width;

    void stretch(double from, double to, Color color) => canvas.drawArc(
      ring,
      angleOf(from),
      angleOf(to) - angleOf(from),
      false,
      arc..color = color,
    );

    stretch(0, WearDial.full, track);
    if (!small) {
      // The round end of the red part first, then the amber part over its
      // start.
      stretch(1.02, WearDial.full, Color.lerp(ground, bad, .6)!);
      arc.strokeCap = StrokeCap.butt;
      stretch(WearDial.warnFrom, 1, Color.lerp(ground, warn, .55)!);
      stretch(1, 1.03, Color.lerp(ground, bad, .6)!);
      arc.strokeCap = StrokeCap.round;
    }
    final tone = value >= 1
        ? bad
        : value >= WearDial.warnFrom
        ? warn
        : calm;
    if (value > .004) stretch(0, value, tone);

    if (!small) _ticks(canvas, c, r);
    _needle(canvas, c, r, small);
  }

  void _ticks(Canvas canvas, Offset c, double r) {
    final tick = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i <= 25; i++) {
      final d = Offset.fromDirection(angleOf(i * .05));
      final long = i % 5 == 0;
      canvas.drawLine(
        c + d * r * .86,
        c + d * r * (long ? .76 : .81),
        tick
          ..strokeWidth = r * (long ? .022 : .014)
          ..color = ink.withValues(alpha: long ? .8 : .36),
      );
    }
  }

  void _needle(Canvas canvas, Offset c, double r, bool small) {
    final d = Offset.fromDirection(angleOf(value));
    final side = Offset(-d.dy, d.dx);
    final reach = r * (small ? .6 : .72);
    final base = r * (small ? .1 : .05);
    final needle = Path()
      ..addPolygon([
        c + side * base - d * r * .16,
        c + side * base * .25 + d * reach,
        c - side * base * .25 + d * reach,
        c - side * base - d * r * .16,
      ], true);
    if (!small) {
      canvas.drawPath(
        needle.shift(Offset(r * .015, r * .04)),
        Paint()..color = Colors.black.withValues(alpha: .35),
      );
    }
    canvas.drawPath(
      needle,
      Paint()
        ..color = ink
        ..style = PaintingStyle.fill,
    );
    final hub = r * (small ? .17 : .12);
    if (small) {
      canvas.drawCircle(c, hub, Paint()..color = ink);
      return;
    }
    final steel = Plate.steel.fill;
    canvas.drawCircle(
      c,
      hub,
      Paint()
        ..shader = ui.Gradient.linear(
          c - Offset(hub, hub),
          c + Offset(hub, hub),
          [
            Color.lerp(steel, Colors.white, .6)!,
            steel,
            Color.lerp(steel, Colors.black, .45)!,
          ],
          const [0, .5, 1],
        ),
    );
    canvas.drawCircle(
      c,
      hub * .36,
      Paint()..color = Color.lerp(steel, Colors.black, .6)!,
    );
  }

  @override
  bool shouldRepaint(DialPainter old) =>
      old.value != value || old.ink != ink || old.track != track;
}
