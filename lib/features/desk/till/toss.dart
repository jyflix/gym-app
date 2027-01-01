import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Lets things fly: what you take off a shelf hops up, tumbles and falls into
/// the basket. Wrap the screen in it and call [TossState.toss].
class Toss extends StatefulWidget {
  const Toss({super.key, required this.child});

  final Widget child;

  @override
  State<Toss> createState() => TossState();
}

class TossState extends State<Toss> {
  final List<_Flight> _flights = [];

  /// Throws [thing] from its place at [from] into the middle of [into], where
  /// it arrives at [endScale] of its size, then calls [onLand]. Lands at once
  /// when the person wants less motion.
  void toss(
    Widget thing, {
    required BuildContext from,
    required BuildContext into,
    required VoidCallback onLand,
    double endScale = 1,
  }) {
    final layer = context.findRenderObject();
    final a = from.findRenderObject();
    final b = into.findRenderObject();
    if (Motion.reduced(context) ||
        layer is! RenderBox ||
        a is! RenderBox ||
        b is! RenderBox) {
      return onLand();
    }
    Rect place(RenderBox box) =>
        layer.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
    late final _Flight flight;
    flight = _Flight(
      thing: thing,
      from: place(a),
      to: place(b),
      endScale: endScale,
      onLand: () {
        if (!mounted) return;
        setState(() => _flights.remove(flight));
        onLand();
      },
    );
    setState(() => _flights.add(flight));
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      for (final f in _flights) _Flying(f, key: ObjectKey(f)),
    ],
  );
}

class _Flight {
  const _Flight({
    required this.thing,
    required this.from,
    required this.to,
    required this.endScale,
    required this.onLand,
  });

  final Widget thing;
  final Rect from;
  final Rect to;
  final double endScale;
  final VoidCallback onLand;
}

class _Flying extends StatefulWidget {
  const _Flying(this.flight, {super.key});

  final _Flight flight;

  @override
  State<_Flying> createState() => _FlyingState();
}

class _FlyingState extends State<_Flying> with SingleTickerProviderStateMixin {
  /// Pixels per second, per second.
  static const _gravity = 3900.0;
  static const _hop = 58.0;

  late final Offset _start = widget.flight.from.center;
  late final Offset _end = widget.flight.to.center;

  /// Speed of the hop, and the time until it is down in the basket. Something
  /// from a shelf below the basket has to hop higher.
  late final double _rise = math.max(_hop, _start.dy - _end.dy + _hop);
  late final double _lift = math.sqrt(2 * _gravity * _rise);
  late final double _seconds =
      _lift / _gravity +
      math.sqrt(2 * (_end.dy - _start.dy + _rise) / _gravity);
  late final _t = AnimationController(
    vsync: this,
    duration: Duration(microseconds: (_seconds * 1e6).round()),
  );

  @override
  void initState() {
    super.initState();
    _t.forward().whenComplete(() {
      if (mounted) widget.flight.onLand();
    });
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.flight;
    final way = _end.dx < _start.dx ? -1.0 : 1.0;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, child) {
            final v = _t.value;
            final s = v * _seconds;
            final x = _start.dx + (_end.dx - _start.dx) * v;
            final y = _start.dy - _lift * s + _gravity * s * s / 2;
            final scale =
                1 +
                .14 * math.sin(math.pi * math.min(1, v * 1.5)) +
                (f.endScale - 1) * Curves.easeIn.transform(v);
            return Align(
              alignment: Alignment.topLeft,
              child: Transform(
                transform: Matrix4.identity()
                  ..translateByDouble(
                    x - f.from.width / 2,
                    y - f.from.height / 2,
                    0,
                    1,
                  ),
                child: Transform.rotate(
                  angle: way * 1.5 * math.pow(v, 1.3),
                  child: Transform.scale(scale: scale, child: child),
                ),
              ),
            );
          },
          child: SizedBox.fromSize(size: f.from.size, child: f.thing),
        ),
      ),
    );
  }
}
