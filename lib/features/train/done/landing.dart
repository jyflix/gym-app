import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Sets a block down with some weight: it comes from a little above, slightly
/// too big, and lands with a thud you can feel.
class Landing extends StatefulWidget {
  const Landing({super.key, required this.child, this.thud = Haptic.light});

  final Widget child;
  final Haptic thud;

  @override
  State<Landing> createState() => _LandingState();
}

class _LandingState extends State<Landing> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  bool _started = false;
  bool _down = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _c.value = 1;
      return;
    }
    _c.addListener(() {
      if (_down || _c.value < .96) return;
      _down = true;
      Haptics.fire(widget.thud);
    });
    _c.springTo(1, mass: Mass.kg15);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final v = _c.value;
      // The structure stays the same at rest, so the child keeps its state.
      return Opacity(
        opacity: (v * 1.6).clamp(0, 1),
        child: Transform.translate(
          offset: Offset(0, -22 * (1 - v)),
          child: Transform.scale(scale: 1.14 - .14 * v, child: child),
        ),
      );
    },
    child: widget.child,
  );
}
