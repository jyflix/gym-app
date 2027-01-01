import 'dart:ui' as ui;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'tag_shape.dart';

/// The rail in the workshop with the job at hand on it. The tag swings when it
/// arrives and each time [pushes] goes up. Without a [child] the wire is empty.
class WorkshopRail extends StatelessWidget {
  const WorkshopRail({super.key, required this.child, this.pushes = 0});

  final Widget? child;
  final int pushes;

  static const _rail = 9.0;

  /// From the top of the rail to the top of the tag.
  static const drop = 36.0;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned(
        left: 0,
        right: 0,
        top: 0,
        height: _rail,
        child: CustomPaint(painter: _RailPainter()),
      ),
      Padding(
        padding: KScreen.pagePadding(context),
        child: _Swing(
          pushes: pushes,
          pivot: _rail / 2,
          child: CustomPaint(
            painter: const _WirePainter(front: false),
            foregroundPainter: const _WirePainter(front: true),
            child: Padding(
              padding: const EdgeInsets.only(top: drop),
              child:
                  child ??
                  const SizedBox(
                    width: double.infinity,
                    height: TagShape.holeTop + 12,
                  ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _RailPainter extends CustomPainter {
  const _RailPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final steel = Plate.steel.fill;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(0, size.height),
          [
            Color.lerp(steel, Colors.white, .7)!,
            steel,
            Color.lerp(steel, Colors.black, .45)!,
          ],
          const [0, .45, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_RailPainter old) => false;
}

/// A loop of wire over the rail and through the hole. One half runs behind the
/// tag, the other in front of it.
class _WirePainter extends CustomPainter {
  const _WirePainter({required this.front});

  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    const hole = WorkshopRail.drop + TagShape.holeTop;
    final steel = Plate.steel.fill;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = front
          ? Color.lerp(steel, Colors.white, .55)!
          : Color.lerp(steel, Colors.black, .3)!;
    final path = Path();
    if (front) {
      path
        ..moveTo(x + 5, -1.5)
        ..cubicTo(x - 13, -3, x - 11, 24, x - 1, hole + 5);
    } else {
      path
        ..moveTo(x + 6, 9)
        ..cubicTo(x + 11, 24, x + 8, hole - 16, x - 1, hole + 5);
    }
    canvas.drawPath(path, wire);
  }

  @override
  bool shouldRepaint(_WirePainter old) => false;
}

/// A pendulum. It comes to rest by itself.
class _Swing extends StatefulWidget {
  const _Swing({
    required this.pushes,
    required this.pivot,
    required this.child,
  });

  final int pushes;

  /// How far below the top it turns.
  final double pivot;
  final Widget child;

  @override
  State<_Swing> createState() => _SwingState();
}

class _SwingState extends State<_Swing> with SingleTickerProviderStateMixin {
  late final AnimationController _angle = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  bool _started = false;

  static const _gravity = SpringDescription(
    mass: 1,
    stiffness: 62,
    damping: 3.1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _push();
  }

  @override
  void didUpdateWidget(_Swing old) {
    super.didUpdateWidget(old);
    if (widget.pushes > old.pushes) _push();
  }

  void _push() {
    if (Motion.reduced(context)) return;
    _angle.animateWith(
      SpringSimulation(
        _gravity,
        _angle.value,
        0,
        _angle.velocity + .55,
        tolerance: const Tolerance(distance: .0006, velocity: .004),
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _angle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _angle,
    builder: (context, child) => Transform.rotate(
      angle: _angle.value,
      alignment: Alignment.topCenter,
      origin: Offset(0, widget.pivot),
      child: child,
    ),
    child: widget.child,
  );
}
