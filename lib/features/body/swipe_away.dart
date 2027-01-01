import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Swipe a row to the left to take it off the list. It follows the finger, arms
/// with a click once it is far enough, and then slides out and closes the gap.
class SwipeAway extends StatefulWidget {
  const SwipeAway({
    super.key,
    required this.child,
    required this.onGone,
    this.label = 'Remove',
    this.arrives = false,
  });

  final Widget child;

  /// Called once the row has left. Take the item off the list here.
  final VoidCallback onGone;
  final String label;

  /// Opens up when it appears, for something that was just added.
  final bool arrives;

  @override
  State<SwipeAway> createState() => _SwipeAwayState();
}

class _SwipeAwayState extends State<SwipeAway> with TickerProviderStateMixin {
  /// Distance from its place in pixels, negative to the left.
  late final _x = AnimationController.unbounded(vsync: this, value: 0);
  late final _height = AnimationController(
    vsync: this,
    duration: Motion.slow,
    reverseDuration: const Duration(milliseconds: 200),
    value: widget.arrives ? 0 : 1,
  );
  double _width = 1;
  bool _armed = false;
  bool _leaving = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!widget.arrives) return;
    Motion.reduced(context) ? _height.value = 1 : _height.forward();
  }

  @override
  void dispose() {
    _x.dispose();
    _height.dispose();
    super.dispose();
  }

  void _drag(DragUpdateDetails d) {
    if (_leaving) return;
    final x = _x.value + d.delta.dx;
    // It gives a little to the right, but does not go there.
    _x.value = x > 0 ? _x.value + d.delta.dx * .25 : x;
    final armed = -_x.value > _width * .34;
    if (armed == _armed) return;
    Haptics.fire(Haptic.medium);
    setState(() => _armed = armed);
  }

  void _release(DragEndDetails d) {
    if (_leaving) return;
    final speed = d.velocity.pixelsPerSecond.dx;
    if (_armed || (speed < -900 && _x.value < -24)) {
      _leave(speed);
    } else {
      _x.springTo(0, velocity: speed);
      setState(() => _armed = false);
    }
  }

  Future<void> _leave([double speed = 0]) async {
    if (_leaving) return;
    setState(() {
      _leaving = true;
      _armed = true;
    });
    if (!Motion.reduced(context)) {
      await _x.animateTo(
        -_width,
        duration: const Duration(milliseconds: 170),
        curve: speed < -900 ? Curves.linear : Curves.easeIn,
      );
      if (!mounted) return;
      await _height.reverse();
    }
    if (!mounted) return;
    widget.onGone();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    // Still on the list, so it was not allowed to go. Bring it back.
    setState(() => _leaving = _armed = false);
    _x.value = 0;
    _height.forward();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: widget.label): _leave,
      },
      child: SizeTransition(
        sizeFactor: _height.drive(CurveTween(curve: Motion.move)),
        alignment: Alignment.topCenter,
        child: LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return GestureDetector(
              onHorizontalDragStart: (_) => _x.stop(),
              onHorizontalDragUpdate: _drag,
              onHorizontalDragEnd: _release,
              onHorizontalDragCancel: () => _leaving ? null : _x.springTo(0),
              child: AnimatedBuilder(
                animation: _x,
                builder: (context, child) => Stack(
                  children: [
                    if (_x.value < 0)
                      Positioned.fill(
                        child: ColoredBox(
                          color: k.badSoft,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 20),
                              child: SpringBuilder(
                                to: _armed ? 1.25 : .9,
                                mass: Mass.kg1,
                                builder: (context, v, icon) =>
                                    Transform.scale(scale: v, child: icon),
                                child: Icon(
                                  Ph.trashFill,
                                  size: 20,
                                  color: k.bad,
                                ),
                              ),
                            ),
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
              ),
            );
          },
        ),
      ),
    );
  }
}
