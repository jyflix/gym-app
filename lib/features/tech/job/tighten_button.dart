import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Hold it and something tightens. Let go early and it works itself loose
/// again. At the end it sits, and [onTight] runs.
class TightenButton extends StatefulWidget {
  const TightenButton(
    this.label, {
    super.key,
    required this.turn,
    required this.onTight,
  });

  final String label;

  /// Told how far it is, 0 loose to 1 tight, for the bolt to follow.
  final ValueNotifier<double> turn;
  final VoidCallback onTight;

  /// How loose the bolt is after holding for [share] of the time. It turns
  /// easily at first and gets heavy toward the end.
  static double looseAt(double share) =>
      math.pow(1 - share.clamp(0.0, 1.0), 1.7).toDouble();

  @override
  State<TightenButton> createState() => _TightenButtonState();
}

class _TightenButtonState extends State<TightenButton>
    with SingleTickerProviderStateMixin {
  static const _clicks = 12;

  late final AnimationController _hold =
      AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1500),
          reverseDuration: const Duration(milliseconds: 420),
          // The time it takes is what makes it safe, also for someone who
          // switched animations off.
          animationBehavior: AnimationBehavior.preserve,
        )
        ..addListener(_follow)
        ..addStatusListener(_settle);
  int _click = 0;
  bool _tight = false;

  /// A finger is on it, so losing the focus of the keyboard means nothing.
  bool _touched = false;

  void _follow() {
    final v = _hold.value;
    widget.turn.value = Motion.reduced(context) && v < 1 ? 0 : v;
    if (_hold.status != AnimationStatus.forward) return;
    final click = ((1 - TightenButton.looseAt(v)) * _clicks).floor();
    if (click <= _click || click == _clicks) return;
    _click = click;
    Haptics.fire(Haptic.select);
  }

  void _settle(AnimationStatus status) {
    if (status != AnimationStatus.completed || _tight) return;
    Haptics.fire(Haptic.heavy);
    setState(() => _tight = true);
    widget.onTight();
  }

  void _down() {
    if (_tight) return;
    _click = 0;
    _hold.forward();
  }

  void _up() {
    if (!_tight && !_hold.isCompleted) _hold.reverse();
  }

  void _lift() {
    _touched = false;
    _up();
  }

  /// Holding a key down is holding the wrench.
  KeyEventResult _key(KeyEvent event) {
    if (!FocusRing.presses(event)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) _down();
    if (event is KeyUpEvent) _up();
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      button: true,
      label: widget.label,
      hint: 'Double tap and hold to confirm',
      onLongPress: () => _hold.value = 1,
      excludeSemantics: true,
      child: FocusRing(
        radius: 17,
        onKey: _key,
        onLeft: () => _touched ? null : _up(),
        child: RawGestureDetector(
          gestures: {
            // A long press keeps going when the thumb slips a little.
            LongPressGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  LongPressGestureRecognizer
                >(
                  () => LongPressGestureRecognizer(
                    duration: const Duration(milliseconds: 80),
                  ),
                  (press) => press
                    ..onLongPressDown = ((_) {
                      _touched = true;
                      // Puts the keyboard of the note away.
                      FocusManager.instance.primaryFocus?.unfocus();
                      _down();
                    })
                    ..onLongPressUp = _lift
                    ..onLongPressCancel = _lift,
                ),
          },
          child: AnimatedBuilder(
            animation: _hold,
            builder: (context, _) {
              final v = _hold.value;
              Widget label(Color ink) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(_tight ? Ph.check : Ph.wrenchFill, size: 22, color: ink),
                  const H(Gap.sm),
                  Flexible(
                    child: Text(
                      _tight
                          ? 'Tight'
                          : v > .03
                          ? 'Keep holding'
                          : widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KType.label
                          .size(16)
                          .wide(_tight ? 112 : 105 - 20 * v)
                          .tint(ink),
                    ),
                  ),
                ],
              );
              return ClipRRect(
                borderRadius: BorderRadius.circular(17),
                child: SizedBox(
                  height: 64,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(
                        color: k.accentSoft,
                        child: label(k.accentInk),
                      ),
                      ClipRect(
                        clipper: _Filled(v),
                        child: ColoredBox(
                          color: k.accent,
                          child: label(k.onAccent),
                        ),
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

class _Filled extends CustomClipper<Rect> {
  const _Filled(this.share);

  final double share;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * share, size.height);

  @override
  bool shouldReclip(_Filled old) => old.share != share;
}
