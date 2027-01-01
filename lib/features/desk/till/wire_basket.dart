import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'product_art.dart';

/// A wire basket with what is in it sticking out. It gives under everything that
/// lands in it.
class WireBasket extends StatefulWidget {
  const WireBasket({super.key, required this.things, required this.hits});

  /// What is in it, in the order it got there.
  final List<Product> things;

  /// Goes up each time something lands.
  final int hits;

  static const size = Size(88, 84);

  /// Height of a product inside it.
  static const thing = 52.0;

  @override
  State<WireBasket> createState() => _WireBasketState();
}

class _WireBasketState extends State<WireBasket>
    with SingleTickerProviderStateMixin {
  late final _dip = AnimationController.unbounded(vsync: this, value: 0);

  @override
  void didUpdateWidget(WireBasket old) {
    super.didUpdateWidget(old);
    if (widget.hits <= old.hits) return;
    Haptics.fire(Haptic.medium);
    if (Motion.reduced(context)) return;
    _dip.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: const Duration(milliseconds: 420),
          bounce: .45,
        ),
        _dip.value,
        0,
        250,
      ),
    );
  }

  @override
  void dispose() {
    _dip.dispose();
    super.dispose();
  }

  /// Places in the basket, from the back to the front.
  static const _places = [
    (dx: -20.0, dy: 0.0, turn: -.16),
    (dx: 19.0, dy: 1.0, turn: .15),
    (dx: -2.0, dy: -3.0, turn: .05),
    (dx: -25.0, dy: 8.0, turn: -.1),
    (dx: 24.0, dy: 9.0, turn: .1),
  ];

  @override
  Widget build(BuildContext context) {
    final shown = widget.things.length <= _places.length
        ? widget.things
        : widget.things.sublist(widget.things.length - _places.length);
    return AnimatedBuilder(
      animation: _dip,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _dip.value),
        child: Transform.rotate(angle: _dip.value * .005, child: child),
      ),
      child: SizedBox.fromSize(
        size: WireBasket.size,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.bottomCenter,
          children: [
            const Positioned.fill(
              child: CustomPaint(painter: _WirePainter(front: false)),
            ),
            for (final (i, p) in shown.indexed)
              Positioned(
                key: ValueKey(p.id),
                bottom: 15 - _places[i].dy,
                child: SpringBuilder(
                  from: -24,
                  to: 0,
                  mass: Mass.kg5,
                  builder: (context, y, child) => Transform.translate(
                    offset: Offset(_places[i].dx, y),
                    child: Transform.rotate(
                      angle: _places[i].turn,
                      alignment: Alignment.bottomCenter,
                      child: child,
                    ),
                  ),
                  child: ProductArt(product: p, height: WireBasket.thing),
                ),
              ),
            const Positioned.fill(
              child: CustomPaint(painter: _WirePainter(front: true)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The wires: the far side first, then the near side over what is inside.
class _WirePainter extends CustomPainter {
  const _WirePainter({required this.front});

  final bool front;

  @override
  void paint(Canvas canvas, Size size) {
    final steel = Plate.steel.fill;
    final top = size.height - 42;
    final bottom = size.height - 3;
    const lean = 11.0;
    final w = size.width;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = front ? 1.6 : 1.4
      ..color = front
          ? Color.lerp(steel, Colors.white, .5)!
          : Color.lerp(steel, Colors.black, .45)!;
    double side(double y) => lean * (y - top) / (bottom - top);

    if (!front) {
      // The far rim shows above the near one.
      canvas.drawLine(Offset(8, top - 7), Offset(w - 8, top - 7), wire);
      for (var i = 1; i < 7; i++) {
        final x = 8 + (w - 16) * i / 7;
        canvas.drawLine(Offset(x, top - 7), Offset(x, top + 3), wire);
      }
      return;
    }
    for (var i = 1; i < 7; i++) {
      final t = i / 7;
      canvas.drawLine(
        Offset(w * t, top),
        Offset(lean + (w - lean * 2) * t, bottom - 2),
        wire,
      );
    }
    final y = top + 21;
    canvas.drawLine(Offset(side(y), y), Offset(w - side(y), y), wire);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3
      ..color = Color.lerp(steel, Colors.white, .62)!;
    canvas.drawPath(
      Path()
        ..moveTo(1.5, top)
        ..lineTo(lean, bottom - 5)
        ..quadraticBezierTo(lean + 1, bottom, lean + 6, bottom)
        ..lineTo(w - lean - 6, bottom)
        ..quadraticBezierTo(w - lean - 1, bottom, w - lean, bottom - 5)
        ..lineTo(w - 1.5, top),
      edge,
    );
    canvas.drawLine(
      Offset(1.5, top),
      Offset(w - 1.5, top),
      edge..strokeWidth = 4.6,
    );
    // The handle lies folded on the rim.
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(w / 2, top + 1),
        width: w * .46,
        height: 17,
      ),
      .12,
      math.pi - .24,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4
        ..color = Plate.yellow.fill,
    );
  }

  @override
  bool shouldRepaint(_WirePainter old) => old.front != front;
}
