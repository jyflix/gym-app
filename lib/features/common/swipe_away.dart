import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// A row you can push off the list. It follows your finger, springs back when
/// you let go early, and the rows below close the gap once it is gone.
class SwipeAway extends StatefulWidget {
  const SwipeAway({
    super.key,
    required this.child,
    required this.onGone,
    required this.label,
    this.folds = true,
    this.leaving = false,
    this.delay = Duration.zero,
  });

  final Widget child;

  /// Called when a swipe has taken it away. Remove the row from the list here.
  final VoidCallback onGone;

  /// What swiping does, for example "Clear".
  final String label;

  /// Closes its own gap before [onGone]. Turn it off when something around it
  /// does that.
  final bool folds;

  /// Turn on to make it slide off by itself, [delay] from now. Its gap stays.
  final bool leaving;
  final Duration delay;

  /// How long a row needs to leave by itself.
  static const leaveTime = Duration(milliseconds: 220);

  @override
  State<SwipeAway> createState() => _SwipeAwayState();
}

class _SwipeAwayState extends State<SwipeAway> with TickerProviderStateMixin {
  /// Share of the width at which letting go clears the row.
  static const _enough = .34;

  /// Pixels from its place.
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// 1 while it takes up its space, 0 when the gap has closed.
  late final AnimationController _space = AnimationController(
    vsync: this,
    value: 1,
    duration: Motion.base,
  );
  Timer? _wait;
  double _width = 1;
  bool _far = false;
  bool _gone = false;

  @override
  void didUpdateWidget(SwipeAway old) {
    super.didUpdateWidget(old);
    if (widget.leaving && !old.leaving && !_gone) {
      _wait = Timer(widget.delay, () {
        if (!mounted || _gone) return;
        _gone = true;
        _slide(1, SwipeAway.leaveTime, Motion.exit);
      });
    }
  }

  void _drag(DragUpdateDetails d) {
    if (_gone) return;
    _x.value += d.delta.dx;
    final far = _x.value.abs() > _width * _enough;
    if (far == _far) return;
    Haptics.fire(Haptic.select);
    setState(() => _far = far);
  }

  void _release(DragEndDetails d) {
    if (_gone) return;
    final speed = d.velocity.pixelsPerSecond.dx;
    final thrown = speed.abs() > 700 && speed.sign == _x.value.sign;
    if (_far || thrown) {
      _leave(_x.value.sign, speed.abs());
    } else {
      _x.springTo(0, mass: Mass.kg5, velocity: speed);
    }
  }

  /// Slides on at the speed of the finger.
  Future<void> _leave(double side, [double speed = 0]) async {
    if (_gone) return;
    _gone = true;
    Haptics.fire(Haptic.light);
    final ms = (_width - _x.value.abs()) / math.max(speed, 1500) * 1000;
    await _slide(
      side,
      Duration(milliseconds: ms.clamp(60, 240).round()),
      Curves.linear,
    );
    if (!mounted) return;
    if (widget.folds && !Motion.reduced(context)) {
      await _space.animateTo(0, curve: Motion.move);
      if (!mounted) return;
    }
    widget.onGone();
  }

  Future<void> _slide(double side, Duration time, Curve curve) async {
    final to = _width * 1.04 * side;
    if (Motion.reduced(context)) {
      _x.value = to;
    } else {
      await _x.animateTo(to, duration: time, curve: curve);
    }
  }

  @override
  void dispose() {
    _wait?.cancel();
    _x.dispose();
    _space.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: widget.label): () => _leave(1),
      },
      child: SizeTransition(
        sizeFactor: _space,
        alignment: Alignment.topCenter,
        child: GestureDetector(
          onHorizontalDragUpdate: _drag,
          onHorizontalDragEnd: _release,
          child: LayoutBuilder(
            builder: (context, box) {
              _width = math.max(1, box.maxWidth);
              return AnimatedBuilder(
                animation: _x,
                builder: (context, child) => Stack(
                  children: [
                    if (_x.value != 0 && !widget.leaving)
                      Positioned.fill(
                        child: FadeTransition(
                          opacity: _space,
                          child: _Under(
                            label: widget.label,
                            x: _x.value,
                            far: _far || _gone,
                          ),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(_x.value, 0),
                      child: child,
                    ),
                  ],
                ),
                child: ColoredBox(color: k.surface, child: widget.child),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// What shows under the row while it moves.
class _Under extends StatelessWidget {
  const _Under({required this.label, required this.x, required this.far});

  final String label;
  final double x;
  final bool far;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final color = far ? k.ink : k.faint;
    return Container(
      color: k.sunken,
      alignment: x > 0 ? Alignment.centerLeft : Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: Gap.page),
      child: Opacity(
        opacity: (x.abs() / 56).clamp(0, 1),
        child: SpringBuilder(
          to: far ? 1 : .82,
          mass: Mass.kg1,
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Ph.xCircleFill, size: 22, color: color),
              const H(Gap.sm),
              Text(label, style: KType.label.tint(color)),
            ],
          ),
        ),
      ),
    );
  }
}
