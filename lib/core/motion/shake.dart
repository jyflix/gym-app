import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../haptics.dart';
import 'springs.dart';

/// Shakes its child sideways each time [times] goes up: "no, not that".
class Shake extends StatefulWidget {
  const Shake({super.key, required this.times, required this.child});

  final int times;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.times <= old.times) return;
    Haptics.fire(Haptic.heavy);
    if (!Motion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) => Transform.translate(
      offset: Offset(math.sin(_c.value * math.pi * 7) * 11 * (1 - _c.value), 0),
      child: child,
    ),
    child: widget.child,
  );
}
