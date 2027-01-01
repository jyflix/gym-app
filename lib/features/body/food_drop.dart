import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Lets food fall: a picture hops off its row, drops in an arc and lands on the
/// plate. Wrap the whole screen in it and call [FoodDropState.drop].
class FoodDrop extends StatefulWidget {
  const FoodDrop({super.key, required this.child});

  final Widget child;

  @override
  State<FoodDrop> createState() => FoodDropState();
}

class FoodDropState extends State<FoodDrop> {
  final List<_Fall> _falls = [];

  /// Drops [icon] from the middle of [from] onto the middle of [to], then calls
  /// [onLand]. Lands at once when the person wants less motion.
  void drop(
    IconData icon, {
    required BuildContext from,
    required BuildContext to,
    required VoidCallback onLand,
  }) {
    final layer = context.findRenderObject();
    final a = from.findRenderObject();
    final b = to.findRenderObject();
    if (Motion.reduced(context) ||
        layer is! RenderBox ||
        a is! RenderBox ||
        b is! RenderBox) {
      return onLand();
    }
    Offset middle(RenderBox box) =>
        layer.globalToLocal(box.localToGlobal(box.size.center(Offset.zero)));
    late final _Fall fall;
    fall = _Fall(
      icon: icon,
      from: middle(a),
      to: middle(b),
      onLand: () {
        if (!mounted) return;
        setState(() => _falls.remove(fall));
        onLand();
      },
    );
    setState(() => _falls.add(fall));
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      for (final f in _falls) _Falling(f, key: ObjectKey(f)),
    ],
  );
}

class _Fall {
  const _Fall({
    required this.icon,
    required this.from,
    required this.to,
    required this.onLand,
  });

  final IconData icon;
  final Offset from;
  final Offset to;
  final VoidCallback onLand;
}

class _Falling extends StatefulWidget {
  const _Falling(this.fall, {super.key});

  final _Fall fall;

  @override
  State<_Falling> createState() => _FallingState();
}

class _FallingState extends State<_Falling>
    with SingleTickerProviderStateMixin {
  static const _gravity = 4600.0;
  static const _hop = 52.0;
  static const _size = 42.0;

  /// Upward speed for a hop of [_hop], and the time until it is down again.
  late final double _lift = math.sqrt(2 * _gravity * _hop);
  late final double _seconds =
      _lift / _gravity +
      math.sqrt(
        2 *
            math.max(1, widget.fall.to.dy - widget.fall.from.dy + _hop) /
            _gravity,
      );
  late final _t = AnimationController(
    vsync: this,
    duration: Duration(microseconds: (_seconds * 1e6).round()),
  );

  @override
  void initState() {
    super.initState();
    _t.forward().whenComplete(() {
      if (mounted) widget.fall.onLand();
    });
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final f = widget.fall;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _t,
          builder: (context, child) {
            final s = _t.value * _seconds;
            final x = f.from.dx + (f.to.dx - f.from.dx) * _t.value;
            final y = f.from.dy - _lift * s + _gravity * s * s / 2;
            return Align(
              alignment: Alignment.topLeft,
              child: Transform.translate(
                offset: Offset(x - _size / 2, y - _size / 2),
                child: Transform.rotate(
                  angle: (f.to.dx - f.from.dx).sign * _t.value * 1.9,
                  child: Transform.scale(
                    scale: 1.08 - .5 * Curves.easeIn.transform(_t.value),
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(color: k.accent, shape: BoxShape.circle),
            child: Icon(f.icon, size: 21, color: k.onAccent),
          ),
        ),
      ),
    );
  }
}

/// Gives a little under every [hits], like a table when something lands on it.
class Thud extends StatefulWidget {
  const Thud({super.key, required this.hits, required this.child});

  final int hits;
  final Widget child;

  @override
  State<Thud> createState() => _ThudState();
}

class _ThudState extends State<Thud> with SingleTickerProviderStateMixin {
  late final _dip = AnimationController.unbounded(vsync: this, value: 0);

  @override
  void didUpdateWidget(Thud old) {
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
        260,
      ),
    );
  }

  @override
  void dispose() {
    _dip.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _dip,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, _dip.value),
      child: Transform.rotate(angle: _dip.value * .006, child: child),
    ),
    child: widget.child,
  );
}
