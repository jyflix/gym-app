import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/charts/chart_motion.dart' show SpringSet;
import '../../../core/core.dart';

/// What is left of a product, as the weight stack of a machine. The pin marks
/// where it starts to run low. Plates drop on when there is more, and lift off
/// when some is sold.
class WeightStack extends StatefulWidget {
  const WeightStack({
    super.key,
    required this.stock,
    required this.lowAt,
    this.coming = 0,
    this.size = const Size(58, 92),
    this.label,
  });

  final int stock;

  /// The pin sits at this many.
  final int lowAt;

  /// Would be added on top. Drawn lighter.
  final int coming;
  final Size size;
  final String? label;

  /// Most plates on a stack. Four times the warning level fills it.
  static const most = 12;
  static const _pin = most ~/ 4;

  /// Plates for a number of things. Every stack has its pin at the same height,
  /// so they can be compared at a glance.
  static int platesFor(int count, int lowAt) => count <= 0
      ? 0
      : lowAt <= 0
      ? math.min(most, _pin + count)
      : (count * _pin / lowAt).ceil().clamp(1, most);

  @override
  State<WeightStack> createState() => _WeightStackState();
}

class _WeightStackState extends State<WeightStack>
    with TickerProviderStateMixin {
  /// Plates that are there, and plates with the ones that are coming.
  late final SpringSet _plates = SpringSet(this)..place(const [0, 0]);
  bool _started = false;

  List<double> get _goal {
    final there = WeightStack.platesFor(widget.stock, widget.lowAt);
    final then = WeightStack.platesFor(
      widget.stock + widget.coming,
      widget.lowAt,
    );
    return [
      there.toDouble(),
      // A delivery always shows, also on a stack that is nearly full.
      (widget.coming > 0 && then == there
              ? math.min(WeightStack.most, there + 1)
              : then)
          .toDouble(),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) return _plates.place(_goal);
    _plates.aim(_goal, delay: (_) => .16);
  }

  @override
  void didUpdateWidget(WeightStack old) {
    super.didUpdateWidget(old);
    final goal = _goal;
    if (goal[0] == _plates.target(0) && goal[1] == _plates.target(1)) return;
    Motion.reduced(context) ? _plates.place(goal) : _plates.aim(goal);
  }

  @override
  void dispose() {
    _plates.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final low = widget.stock <= widget.lowAt;
    return Semantics(
      label: widget.label,
      image: widget.label != null,
      child: RepaintBoundary(
        child: CustomPaint(
          size: widget.size,
          painter: _StackPainter(
            plates: _plates,
            fill: low ? Plate.yellow.fill : Plate.steel.fill,
            coming: k.accent,
            rod: k.isDark ? k.line : Color.lerp(k.sunken, k.faint, .28)!,
            pin: k.accent,
          ),
        ),
      ),
    );
  }
}

class _StackPainter extends CustomPainter {
  _StackPainter({
    required this.plates,
    required this.fill,
    required this.coming,
    required this.rod,
    required this.pin,
  }) : super(repaint: plates);

  final SpringSet plates;
  final Color fill;
  final Color coming;
  final Color rod;
  final Color pin;

  @override
  void paint(Canvas canvas, Size size) {
    final room = size.width * .13;
    final body = Rect.fromLTRB(room, 0, size.width - room, size.height);
    final pitch = (size.height - 5) / WeightStack.most;
    final tall = pitch * .84;

    // The rods show how tall a full stack is.
    final rods = Paint()..color = rod;
    for (final x in [.27, .73]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(body.left + body.width * x, (size.height + 3) / 2),
            width: math.max(2, size.width * .045),
            height: size.height - 3,
          ),
          const Radius.circular(2),
        ),
        rods,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(body.left + body.width * .14, 0, body.width * .72, 3.4),
        const Radius.circular(1.7),
      ),
      rods,
    );

    final there = plates[0];
    final then = math.max(there, plates[1]);
    for (var i = 0; i < then; i++) {
      // The springs swing a little too far. That is not another plate.
      final on = ((then - i - .3) / .7).clamp(0.0, 1.0);
      if (on == 0) continue;
      final solid = (there - i).clamp(0.0, 1.0);
      // A plate falls the last bit onto the one below.
      final drop = (1 - on) * pitch * 3.2;
      final bottom = size.height - pitch * i - drop;
      _plate(
        canvas,
        Rect.fromLTWH(body.left, bottom - tall, body.width, tall),
        Color.lerp(coming, fill, solid)!,
        on * (.45 + .55 * solid),
      );
    }

    // The pin goes into the last plate before it runs low.
    final y = size.height - pitch * (WeightStack._pin - .42);
    final ball = size.width * .062;
    final ink = Paint()
      ..color = pin
      ..strokeWidth = ball * .9
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(body.right - body.width * .2, y),
      Offset(size.width - ball, y),
      ink,
    );
    canvas.drawCircle(Offset(size.width - ball, y), ball, ink);
  }

  void _plate(Canvas canvas, Rect r, Color color, double alpha) {
    final light = Color.lerp(color, Colors.white, .42)!;
    final dark = Color.lerp(color, Colors.black, .22)!;
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(r.height * .3)),
      Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          [
            for (final c in [light, color, dark]) c.withValues(alpha: alpha),
          ],
          const [0, .4, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_StackPainter old) => true;
}
