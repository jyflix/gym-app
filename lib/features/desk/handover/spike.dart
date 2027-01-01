import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The done pile: a steel pin on a plate, with every finished note speared on
/// it. It gives a little when another one lands.
class Spike extends StatefulWidget {
  const Spike({super.key, required this.count});

  final int count;

  static const size = Size(150, 138);

  /// How wide a note is once it is on the pin.
  static const paper = 92.0;
  static const _most = 11;
  static const _step = 6.0;
  static const _ground = 104.0;

  /// The middle of the note on top, when [count] notes are on the pin.
  static Offset topOf(int count) =>
      Offset(size.width / 2, _ground - _step * math.min(count, _most));

  @override
  State<Spike> createState() => _SpikeState();
}

class _SpikeState extends State<Spike> with SingleTickerProviderStateMixin {
  /// How far the pile is pressed together.
  late final AnimationController _press = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void didUpdateWidget(Spike old) {
    super.didUpdateWidget(old);
    if (widget.count <= old.count || Motion.reduced(context)) return;
    _press.springTo(0, mass: Mass.kg15, velocity: 11);
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return RepaintBoundary(
      child: CustomPaint(
        size: Spike.size,
        painter: _SpikePainter(
          press: _press,
          count: widget.count,
          plate: k.accent,
          paper: Plate.white.fill,
          ink: k.floor,
        ),
      ),
    );
  }
}

class _SpikePainter extends CustomPainter {
  _SpikePainter({
    required this.press,
    required this.count,
    required this.plate,
    required this.paper,
    required this.ink,
  }) : super(repaint: press);

  final Animation<double> press;
  final int count;
  final Color plate;
  final Color paper;
  final Color ink;

  /// How flat things lie, seen from the front.
  static const _flat = .3;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    _base(canvas, Offset(x, Spike._ground + 8));

    final shown = math.min(count, Spike._most);
    final step = Spike._step * (1 - press.value.clamp(-.4, .8) * .6);
    _pin(canvas, x, Spike._ground + 6);
    for (var i = 1; i <= shown; i++) {
      // The pile is cut off at the bottom, so the top one keeps its tilt.
      _note(
        canvas,
        Offset(x, Spike._ground - step * i),
        math.sin((count - shown + i) * 2.4) * .3,
        top: i == shown,
      );
    }
    if (shown > 0) _pin(canvas, x, Spike._ground - step * shown);
  }

  void _base(Canvas canvas, Offset c) {
    final top = Rect.fromCenter(center: c, width: 138, height: 138 * _flat);
    final side = Path()
      ..addOval(top.shift(const Offset(0, 11)))
      ..addRect(Rect.fromLTRB(top.left, c.dy, top.right, c.dy + 11));
    canvas
      ..drawPath(side, Paint()..color = Color.lerp(plate, Colors.black, .42)!)
      ..drawOval(top, Paint()..color = plate)
      ..drawOval(
        Rect.fromCenter(center: c, width: 104, height: 104 * _flat),
        Paint()
          ..color = Color.lerp(plate, Colors.black, .16)!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }

  void _pin(Canvas canvas, double x, double from) {
    final steel = Plate.steel.fill;
    final r = Rect.fromLTRB(x - 2.5, 6, x + 2.5, from);
    final path = Path()
      ..moveTo(x, 0)
      ..lineTo(r.right, 14)
      ..lineTo(r.right, from)
      ..lineTo(r.left, from)
      ..lineTo(r.left, 14)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(steel, Colors.white, .7)!,
            steel,
            Color.lerp(steel, Colors.black, .4)!,
          ],
        ).createShader(r),
    );
  }

  void _note(Canvas canvas, Offset c, double turn, {required bool top}) {
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(1, _flat)
      ..rotate(turn);
    const w = Spike.paper;
    final sheet = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w, height: 66),
      const Radius.circular(4),
    );
    canvas
      ..drawRRect(
        sheet.shift(const Offset(0, 7)),
        Paint()..color = ink.withValues(alpha: .4),
      )
      ..drawRRect(
        sheet,
        Paint()..color = top ? paper : Color.lerp(paper, ink, .09)!,
      );
    if (top) {
      final line = Paint()
        ..color = ink.withValues(alpha: .28)
        ..strokeWidth = 5;
      canvas
        ..drawLine(const Offset(-34, -14), const Offset(26, -14), line)
        ..drawLine(const Offset(-34, 6), const Offset(-10, 6), line);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SpikePainter old) =>
      old.count != count ||
      old.plate != plate ||
      old.paper != paper ||
      old.ink != ink;
}
