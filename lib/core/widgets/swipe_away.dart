import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../haptics.dart';
import '../icons.dart';
import '../motion/fold_away.dart';
import '../motion/spring_builder.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';

/// A row you can push off its list. It follows the finger, arms with a click
/// once it is far enough, springs back when you let go early, and the rows below
/// close the gap once it is gone.
///
/// Screen readers get the same as an action called [label].
class SwipeAway extends StatefulWidget {
  const SwipeAway({
    super.key,
    required this.child,
    required this.onGone,
    required this.label,
    this.deletes = false,
    this.folds = true,
    this.arrives = false,
    this.leaving = false,
    this.delay = Duration.zero,
  });

  final Widget child;

  /// Called once it has left. Take the item off the list here. If it is still
  /// there afterwards, it was not allowed to go, and it comes back.
  final VoidCallback onGone;

  /// What swiping does, for example "Clear".
  final String label;

  /// Something is lost by this: it only goes to the left and shows a red bin.
  /// Otherwise both directions clear it.
  final bool deletes;

  /// Closes its own gap before [onGone]. Turn it off when something around it
  /// does that.
  final bool folds;

  /// Opens up when it appears, for something that was just added.
  final bool arrives;

  /// Turn on to make it slide off by itself, [delay] from now. Its gap stays.
  final bool leaving;
  final Duration delay;

  /// How long a row needs to leave by itself.
  static const leaveTime = Duration(milliseconds: 220);

  @override
  State<SwipeAway> createState() => _SwipeAwayState();
}

class _SwipeAwayState extends State<SwipeAway> with TickerProviderStateMixin {
  /// Share of the width at which letting go takes it away.
  static const _enough = .34;

  /// Pixels from its place.
  late final _x = AnimationController.unbounded(vsync: this, value: 0);

  /// 1 while it takes up its space, 0 when the gap has closed.
  late final _space = AnimationController(
    vsync: this,
    duration: Motion.slow,
    reverseDuration: Motion.base,
    value: widget.arrives ? 0 : 1,
  );
  Timer? _wait;
  double _width = 1;
  bool _armed = false;
  bool _gone = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.arrives) return;
    Motion.reduced(context) ? _space.value = 1 : _space.forward();
  }

  @override
  void didUpdateWidget(SwipeAway old) {
    super.didUpdateWidget(old);
    if (!widget.leaving || old.leaving || _gone) return;
    _wait = Timer(widget.delay, () {
      if (!mounted || _gone) return;
      _gone = true;
      _slide(1, SwipeAway.leaveTime, Motion.exit);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _x.dispose();
    _space.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    if (_gone) return;
    final x = _x.value + d.delta.dx;
    // To the other side it only gives a little.
    _x.value = widget.deletes && x > 0 ? _x.value + d.delta.dx * .25 : x;
    final far = _x.value.abs() > _width * _enough;
    if (far == _armed) return;
    Haptics.fire(widget.deletes ? Haptic.medium : Haptic.select);
    setState(() => _armed = far);
  }

  void _release(DragEndDetails d) {
    if (_gone) return;
    final speed = d.velocity.pixelsPerSecond.dx;
    final side = _x.value.sign;
    final thrown = speed.abs() > 700 && speed.sign == side;
    if ((_armed || thrown) && !(widget.deletes && side > 0)) {
      _leave(side, speed.abs());
    } else {
      _x.springTo(0, velocity: speed);
      if (_armed) setState(() => _armed = false);
    }
  }

  void _cancel() {
    if (!_gone) _x.springTo(0);
  }

  /// Slides on at the speed of the finger.
  Future<void> _leave(double side, [double speed = 0]) async {
    if (_gone) return;
    setState(() => _gone = _armed = true);
    Haptics.fire(Haptic.light);
    final ms = (_width - _x.value.abs()) / math.max(speed, 1500) * 1000;
    await _slide(
      side,
      Duration(milliseconds: ms.clamp(60, 240).round()),
      Curves.linear,
    );
    if (!mounted) return;
    if (widget.folds && !Motion.reduced(context)) {
      await _space.reverse();
      if (!mounted) return;
    }
    widget.onGone();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !widget.folds) return;
    setState(() => _gone = _armed = false);
    _x.value = 0;
    _space.forward();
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
  Widget build(BuildContext context) => Semantics(
    customSemanticsActions: {
      CustomSemanticsAction(label: widget.label): () =>
          _leave(widget.deletes ? -1 : 1),
    },
    child: AnimatedBuilder(
      animation: _space,
      builder: (context, child) =>
          FoldAway(amount: Motion.move.transform(_space.value), child: child!),
      child: GestureDetector(
        onHorizontalDragStart: (_) => _gone ? null : _x.stop(),
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: _release,
        onHorizontalDragCancel: _cancel,
        child: LayoutBuilder(
          builder: (context, box) {
            _width = math.max(1, box.maxWidth);
            return AnimatedBuilder(
              animation: _x,
              builder: (context, child) => Stack(
                children: [
                  if (_x.value != 0 && !widget.leaving)
                    Positioned.fill(
                      child: _Under(
                        label: widget.label,
                        deletes: widget.deletes,
                        x: _x.value,
                        armed: _armed,
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(_x.value, 0),
                    child: child,
                  ),
                ],
              ),
              child: ColoredBox(color: context.k.surface, child: widget.child),
            );
          },
        ),
      ),
    ),
  );
}

/// What shows under the row while it moves.
class _Under extends StatelessWidget {
  const _Under({
    required this.label,
    required this.deletes,
    required this.x,
    required this.armed,
  });

  final String label;
  final bool deletes;
  final double x;
  final bool armed;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final color = deletes ? k.bad : (armed ? k.ink : k.faint);
    return Container(
      color: deletes ? k.badSoft : k.sunken,
      alignment: x > 0 ? Alignment.centerLeft : Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: Gap.page),
      child: Opacity(
        opacity: (x.abs() / 56).clamp(0, 1),
        child: SpringBuilder(
          to: armed ? 1.08 : .84,
          mass: Mass.kg1,
          builder: (context, v, child) =>
              Transform.scale(scale: v, child: child),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                deletes ? Ph.trashFill : Ph.xCircleFill,
                size: 21,
                color: color,
              ),
              const H(Gap.sm),
              Text(label, style: KType.label.tint(color)),
            ],
          ),
        ),
      ),
    );
  }
}
