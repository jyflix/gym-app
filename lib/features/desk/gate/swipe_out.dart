import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A row you can push out of the door. It follows the finger to the right and
/// comes back when you let go early, or when [onOut] says no.
class SwipeOut extends StatefulWidget {
  const SwipeOut({
    super.key,
    required this.child,
    required this.onOut,
    this.label = 'Check out',
  });

  final Widget child;

  /// Checks the person out. Returns whether they really left.
  final Future<bool> Function() onOut;
  final String label;

  @override
  State<SwipeOut> createState() => _SwipeOutState();
}

class _SwipeOutState extends State<SwipeOut>
    with SingleTickerProviderStateMixin {
  /// Share of the width at which letting go means out.
  static const _enough = .36;

  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  double _width = 1;
  bool _far = false;
  bool _busy = false;

  void _drag(DragUpdateDetails d) {
    if (_busy) return;
    _x.value = math.max(0, _x.value + d.delta.dx);
    final far = _x.value > _width * _enough;
    if (far == _far) return;
    Haptics.fire(far ? Haptic.medium : Haptic.select);
    setState(() => _far = far);
  }

  void _release(DragEndDetails d) {
    if (_busy) return;
    final speed = d.velocity.pixelsPerSecond.dx;
    if (_far && speed > -300 || speed > 900 && _x.value > 40) {
      _leave();
    } else {
      _back(speed);
    }
  }

  void _back([double speed = 0]) {
    setState(() => _far = false);
    if (Motion.reduced(context)) {
      _x.value = 0;
    } else {
      _x.springTo(0, mass: Mass.kg5, velocity: speed);
    }
  }

  Future<void> _leave() async {
    _busy = true;
    setState(() => _far = true);
    if (Motion.reduced(context)) {
      _x.value = _width;
    } else {
      await _x.animateTo(
        _width,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
    final out = await widget.onOut();
    _busy = false;
    if (!out && mounted) _back();
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: widget.label): _leave,
      },
      child: GestureDetector(
        onHorizontalDragUpdate: _drag,
        onHorizontalDragEnd: _release,
        onHorizontalDragCancel: () {
          if (!_busy && _x.value > 0) _back();
        },
        child: LayoutBuilder(
          builder: (context, box) {
            _width = math.max(1, box.maxWidth);
            return AnimatedBuilder(
              animation: _x,
              builder: (context, child) => Stack(
                children: [
                  if (_x.value > .5)
                    Positioned.fill(
                      child: _Doorway(
                        label: widget.label,
                        x: _x.value,
                        far: _far,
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
    );
  }
}

/// What shows behind a row on its way out.
class _Doorway extends StatelessWidget {
  const _Doorway({required this.label, required this.x, required this.far});

  final String label;
  final double x;
  final bool far;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = far ? k.onAccent : k.muted;
    return AnimatedContainer(
      duration: Motion.fast,
      color: far ? k.accent : k.sunken,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: Gap.page),
      child: Opacity(
        opacity: (x / 60).clamp(0, 1),
        child: SpringBuilder(
          to: far ? 1 : .86,
          mass: Mass.kg1,
          builder: (context, v, child) => Transform.scale(
            scale: v,
            alignment: Alignment.centerLeft,
            child: child,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Ph.signOutFill, size: 22, color: ink),
              const H(Gap.sm),
              Text(label, style: KType.label.tint(ink)),
            ],
          ),
        ),
      ),
    );
  }
}
