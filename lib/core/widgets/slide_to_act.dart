import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/cross_fade.dart';
import '../haptics.dart';
import '../icons.dart';
import '../motion/focus_ring.dart';
import '../motion/springs.dart';
import '../paint/plate.dart';
import '../theme/palette.dart';
import '../theme/type.dart';

/// Slide to confirm. The thumb is a plate that really rolls along the bar, so
/// letting go early lets it roll back.
///
/// [onDone] runs when it reaches the end. Return false to send it back.
class SlideToAct extends StatefulWidget {
  const SlideToAct(
    this.label, {
    super.key,
    required this.onDone,
    this.icon = Ph.caretDoubleRight,
    this.doneIcon = Ph.check,
    this.onFloor = true,
    this.resetAfter = const Duration(milliseconds: 900),
  });

  final String label;
  final Future<bool?> Function() onDone;
  final IconData icon;
  final IconData doneIcon;

  /// Colours for use on the dark floor.
  final bool onFloor;

  /// Rolls back after this long, ready to be used again.
  final Duration resetAfter;

  @override
  State<SlideToAct> createState() => _SlideToActState();
}

class _SlideToActState extends State<SlideToAct> with TickerProviderStateMixin {
  static const _height = 64.0;
  static const _inset = 5.0;
  static const _thumb = _height - _inset * 2;

  /// 0 at the start of the bar, 1 at the end.
  late final AnimationController _x = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final AnimationController _hint = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _done = false;
  double _travel = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _hint.stop() : _hint.repeat();
  }

  @override
  void dispose() {
    _x.dispose();
    _hint.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_done) return;
    setState(() => _done = true);
    Haptics.fire(Haptic.heavy);
    _x.springTo(1, mass: Mass.kg1);
    final ok = await widget.onDone();
    if (!mounted) return;
    if (ok != false) await Future<void>.delayed(widget.resetAfter);
    if (!mounted) return;
    setState(() => _done = false);
    _x.springTo(0, mass: Mass.kg15);
  }

  void _release(double velocity) {
    if (_done) return;
    if (_x.value > .78 || (_x.value > .35 && velocity > 900)) {
      _finish();
    } else {
      _x.springTo(0, mass: Mass.kg15, velocity: velocity / _travel);
    }
  }

  KeyEventResult _key(KeyEvent event) {
    if (!FocusRing.presses(event)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _finish();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final track = widget.onFloor ? k.floorRaised : k.sunken;
    final text = widget.onFloor ? k.onFloor : k.ink;
    return Semantics(
      button: true,
      label: widget.label,
      hint: 'Double tap to confirm',
      onTap: _finish,
      excludeSemantics: true,
      child: FocusRing(
        radius: _height / 2,
        onKey: _key,
        child: SizedBox(
          height: _height,
          child: LayoutBuilder(
            builder: (context, box) {
              _travel = math.max(1, box.maxWidth - _thumb - _inset * 2);
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: track,
                  borderRadius: BorderRadius.circular(_height / 2),
                ),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_x, _hint]),
                  builder: (context, _) {
                    final v = _x.value.clamp(-.02, 1.02);
                    final dx = _inset + _travel * v;
                    return Stack(
                      children: [
                        // The bar fills behind the plate.
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          width: dx + _thumb + _inset,
                          child: Opacity(
                            opacity: (v * 3).clamp(0, 1),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: k.accent.withValues(alpha: .38),
                                borderRadius: BorderRadius.circular(
                                  _height / 2,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          left: _thumb + _inset * 2,
                          right: 20,
                          child: Opacity(
                            opacity: (1 - v * 2.2).clamp(0, 1),
                            child: Center(
                              child: ShaderMask(
                                blendMode: BlendMode.srcIn,
                                shaderCallback: (r) => LinearGradient(
                                  colors: [
                                    text.withValues(alpha: .62),
                                    text,
                                    text.withValues(alpha: .62),
                                  ],
                                  stops: const [.3, .5, .7],
                                  transform: _Slide(_hint.value * 2.4 - 1.2),
                                ).createShader(r),
                                child: Text(
                                  widget.label,
                                  style: KType.label.size(16),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: dx,
                          top: _inset,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onHorizontalDragStart: _done
                                ? null
                                : (_) {
                                    Haptics.fire(Haptic.light);
                                    _x.stop();
                                  },
                            onHorizontalDragUpdate: _done
                                ? null
                                : (d) => _x.value =
                                      (_x.value + d.delta.dx / _travel).clamp(
                                        0,
                                        1,
                                      ),
                            onHorizontalDragEnd: (d) =>
                                _release(d.velocity.pixelsPerSecond.dx),
                            child: PlateDisc(
                              plate: k.plate,
                              size: _thumb,
                              detail: PlateDetail.simple,
                              turn: _travel * v / (math.pi * _thumb),
                              child: CrossFade(
                                duration: Motion.base,
                                transitionBuilder: (child, a) =>
                                    ScaleTransition(scale: a, child: child),
                                child: Icon(
                                  _done ? widget.doneIcon : widget.icon,
                                  key: ValueKey(_done),
                                  color: k.plate.onFill,
                                  size: 22,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Slide extends GradientTransform {
  const _Slide(this.by);

  final double by;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * by, 0, 0);
}

/// Hold to confirm: fills while you hold, drains when you let go.
class HoldButton extends StatefulWidget {
  const HoldButton(
    this.label, {
    super.key,
    required this.onDone,
    this.holdingLabel = 'Keep holding',
    this.icon,
    this.duration = const Duration(milliseconds: 1100),
    this.danger = false,
  });

  final String label;
  final String holdingLabel;
  final IconData? icon;
  final VoidCallback onDone;
  final Duration duration;
  final bool danger;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
    reverseDuration: const Duration(milliseconds: 260),
    // This is a safety catch and not decoration, so it takes as long for
    // someone who switched animations off.
    animationBehavior: AnimationBehavior.preserve,
  )..addStatusListener(_status);
  int _beat = 0;

  void _status(AnimationStatus s) {
    if (s == AnimationStatus.completed) {
      Haptics.fire(Haptic.heavy);
      widget.onDone();
      _c.reverse();
    }
  }

  void _down() {
    _beat = 0;
    _c.forward();
    _c.addListener(_tick);
  }

  void _tick() {
    final beat = (_c.value * 5).floor();
    if (beat > _beat) {
      _beat = beat;
      Haptics.fire(Haptic.select);
    }
  }

  void _up() {
    _c.removeListener(_tick);
    if (!_c.isCompleted) _c.reverse();
  }

  /// Holding a key down is holding the button.
  KeyEventResult _key(KeyEvent event) {
    if (!FocusRing.presses(event)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _down();
    if (event is KeyUpEvent) _up();
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final fill = widget.danger ? k.bad : k.accent;
    final base = widget.danger ? k.badSoft : k.accentSoft;
    final ink = widget.danger ? k.bad : k.accentInk;
    final onFill = widget.danger
        ? (k.isDark ? k.bg : Colors.white)
        : k.onAccent;
    return Semantics(
      button: true,
      label: widget.label,
      hint: 'Double tap and hold to confirm',
      onLongPress: widget.onDone,
      excludeSemantics: true,
      child: FocusRing(
        radius: 17,
        onKey: _key,
        onLeft: _up,
        child: GestureDetector(
          onTapDown: (_) => _down(),
          onTapUp: (_) => _up(),
          onTapCancel: _up,
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final v = _c.value;
              Widget label(Color c) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, size: 21, color: c),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      v > .04 ? widget.holdingLabel : widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KType.label.size(16).wide(105 - 22 * v).tint(c),
                    ),
                  ),
                ],
              );
              return ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: SizedBox(
                  height: 56,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: base, child: label(ink)),
                      ClipRect(
                        clipper: _LeftPart(v),
                        child: ColoredBox(color: fill, child: label(onFill)),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LeftPart extends CustomClipper<Rect> {
  const _LeftPart(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_LeftPart old) => old.share != share;
}
