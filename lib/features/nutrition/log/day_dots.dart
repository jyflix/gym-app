import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A day as a dot. The closer it came to the plan, the bigger the dot. Without a
/// log it is an empty ring.
class DayDot extends StatelessWidget {
  const DayDot(
    this.closeness, {
    super.key,
    this.size = 12,
    this.onFloor = false,
    this.delay = Duration.zero,
  });

  /// 0 to 1, or null when nothing was logged.
  final double? closeness;
  final double size;

  /// Colours for the dark floor.
  final bool onFloor;
  final Duration delay;

  /// Half a day's energy is as good as nothing, so the scale starts there.
  static double portion(double closeness) =>
      .4 + .6 * ((closeness - .5) / .5).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final v = closeness;
    return SpringBuilder(
      from: 0,
      to: v == null ? 0 : portion(v),
      mass: Mass.kg5,
      delay: delay,
      builder: (context, fill, _) => CustomPaint(
        size: Size.square(size),
        painter: _DotPainter(
          fill: fill.clamp(0, 1.06),
          color: onFloor ? k.floorAccent : k.accentInk,
          rim: onFloor ? k.onFloorMuted : k.faint,
          empty: v == null,
        ),
      ),
    );
  }
}

class _DotPainter extends CustomPainter {
  const _DotPainter({
    required this.fill,
    required this.color,
    required this.rim,
    required this.empty,
  });

  final double fill;
  final Color color;
  final Color rim;
  final bool empty;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final line = size.shortestSide * .125;
    if (empty) {
      canvas.drawCircle(
        c,
        r * .86 - line / 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..color = rim.withValues(alpha: .7),
      );
    }
    if (fill > 0) canvas.drawCircle(c, r * fill, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_DotPainter old) =>
      old.fill != fill ||
      old.color != color ||
      old.rim != rim ||
      old.empty != empty;
}

/// A week of [DayDot]s in a row.
class WeekDots extends StatelessWidget {
  const WeekDots({super.key, required this.week, this.size = 12});

  /// How close each day came to the plan, oldest first.
  final List<double?> week;
  final double size;

  /// From the middle of one day to the next.
  static double stepOf(double size) => size * 1.45;

  @override
  Widget build(BuildContext context) {
    final logged = week.nonNulls.length;
    final close = week.nonNulls.where((v) => v >= .85).length;
    return Semantics(
      label:
          '$logged of ${week.length} days logged, $close of them close to plan',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, day) in week.indexed)
            SizedBox(
              width: stepOf(size),
              child: Center(
                child: DayDot(
                  day,
                  size: size,
                  delay: Duration(milliseconds: 220 + 45 * i),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
