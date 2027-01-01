import 'dart:async';

import 'package:flutter/widgets.dart';

import 'springs.dart';

/// Marks the top of a screen so [Reveal]s know whether they are part of its
/// entrance (staggered) or were scrolled into view later (quick, no stagger).
class RevealScope extends StatefulWidget {
  const RevealScope({super.key, required this.child});

  final Widget child;

  @override
  State<RevealScope> createState() => _RevealScopeState();
}

class _RevealScopeState extends State<RevealScope> {
  final Stopwatch _age = Stopwatch()..start();
  Animation<double>? _arrival;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _arrival = ModalRoute.of(context)?.animation;
  }

  @override
  Widget build(BuildContext context) =>
      _RevealAge(age: _age, arrival: _arrival, child: widget.child);
}

class _RevealAge extends InheritedWidget {
  const _RevealAge({
    required this.age,
    required this.arrival,
    required super.child,
  });

  final Stopwatch age;

  /// The page on its way in. Asked for once per screen: whoever asks the route
  /// builds again each time another page opens on top.
  final Animation<double>? arrival;

  @override
  bool updateShouldNotify(_RevealAge old) => false;
}

/// Brings its child in once: it rises a little, grows to full size and settles.
///
/// Number siblings with [index] to stagger them. Keep indexes small: the delay
/// stops growing after the eighth item.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.index = 0,
    this.from = const Offset(0, 26),
    this.scale = .97,
    this.mass = Mass.kg15,
    this.delay = Duration.zero,
    this.still = false,
  });

  final Widget child;
  final int index;

  /// Is just there. For the rest of a long list: a row keeps what it is when it
  /// changes places with one that makes an entrance.
  final bool still;

  /// Where it starts, in logical pixels from its final place.
  final Offset from;
  final double scale;
  final Mass mass;
  final Duration delay;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final Animation<double> _opacity = _c.drive(_Clamp(1.7));
  Timer? _wait;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (widget.still || Motion.reduced(context)) {
      _c.value = 1;
      return;
    }
    final scope = context.getInheritedWidgetOfExactType<_RevealAge>();
    final late = scope != null && scope.age.elapsedMilliseconds > 700;
    final route = scope == null
        ? ModalRoute.of(context)?.animation
        : scope.arrival;
    final arriving = route != null && route.status == AnimationStatus.forward;
    final wait =
        widget.delay +
        (late ? Duration.zero : Motion.stagger * widget.index.clamp(0, 8)) +
        (arriving ? const Duration(milliseconds: 90) : Duration.zero);
    if (wait == Duration.zero) {
      _c.springTo(1, mass: widget.mass);
    } else {
      _wait = Timer(wait, () {
        if (mounted) _c.springTo(1, mass: widget.mass);
      });
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _opacity,
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        // Always a Transform, also at rest: changing the structure here would
        // throw away the child's state.
        final v = _c.value;
        final s = widget.scale + (1 - widget.scale) * v;
        return Transform(
          transform: Matrix4.identity()
            ..translateByDouble(
              widget.from.dx * (1 - v),
              widget.from.dy * (1 - v),
              0,
              1,
            )
            ..scaleByDouble(s, s, 1, 1),
          alignment: Alignment.center,
          child: child,
        );
      },
      child: widget.child,
    ),
  );
}

class _Clamp extends Animatable<double> {
  _Clamp(this.gain);

  final double gain;

  @override
  double transform(double t) => (t * gain).clamp(0, 1);
}
