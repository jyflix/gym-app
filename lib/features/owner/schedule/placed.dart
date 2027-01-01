import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A block in a [Stack] that travels to its new place when [place] changes: it
/// is picked up, carried over and put down. Places are in days and minutes, so
/// a turned phone moves nothing.
class Placed extends StatefulWidget {
  const Placed({
    super.key,
    required this.place,
    required this.day,
    required this.minute,
    required this.child,
    this.lands = false,
    this.leaving = false,
    this.onGone,
  });

  final Rect place;

  /// Width of a day and height of a minute, in logical pixels.
  final double day;
  final double minute;

  /// Comes down from above the first time it appears.
  final bool lands;

  /// Shrinks away, then calls [onGone].
  final bool leaving;
  final VoidCallback? onGone;
  final Widget child;

  @override
  State<Placed> createState() => _PlacedState();
}

class _PlacedState extends State<Placed> with TickerProviderStateMixin {
  late final AnimationController _way = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  /// 0 gone, 1 there.
  late final AnimationController _there = AnimationController.unbounded(
    vsync: this,
    value: widget.lands ? 0 : 1,
  );
  late final Listenable _moves = Listenable.merge([_way, _there]);
  late Rect _from = widget.place;
  bool _started = false;

  Rect get _now => Rect.lerp(_from, widget.place, _way.value) ?? widget.place;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.lands) return;
    if (Motion.reduced(context)) {
      _there.value = 1;
    } else {
      _there.springTo(1, mass: Mass.kg25);
    }
  }

  @override
  void didUpdateWidget(Placed old) {
    super.didUpdateWidget(old);
    if (old.place != widget.place) {
      _from = Rect.lerp(_from, old.place, _way.value) ?? old.place;
      if (Motion.reduced(context)) {
        _way.value = 1;
      } else {
        _way
          ..value = 0
          ..springTo(1, mass: Mass.kg25, velocity: 0);
      }
    }
    if (old.leaving == widget.leaving) return;
    if (!widget.leaving) {
      _there.springTo(1, mass: Mass.kg15);
    } else if (Motion.reduced(context)) {
      _there.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) => _gone());
    } else {
      _there
          .animateTo(0, duration: Motion.base, curve: Motion.exit)
          .whenComplete(_gone);
    }
  }

  void _gone() {
    if (mounted && widget.leaving) widget.onGone?.call();
  }

  @override
  void dispose() {
    _way.dispose();
    _there.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _moves,
    builder: (context, child) {
      final r = _now;
      final there = _there.value;
      // Highest in the middle of the way.
      final lift = math.sin(_way.value.clamp(0, 1) * math.pi);
      return Positioned(
        left: r.left * widget.day,
        top: r.top * widget.minute,
        width: math.max(0, r.width * widget.day),
        height: math.max(0, r.height * widget.minute),
        child: Opacity(
          opacity: there.clamp(0, 1),
          child: Transform.scale(
            scale: widget.leaving
                ? .8 + .2 * there
                : 1 + .05 * lift + .22 * (1 - there),
            child: child,
          ),
        ),
      );
    },
    child: widget.child,
  );
}
