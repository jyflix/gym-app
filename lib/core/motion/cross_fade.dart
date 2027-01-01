import 'package:flutter/widgets.dart';

/// Fades from one child to the next when its key changes.
///
/// Use it instead of an [AnimatedSwitcher]. That one names what fades after the
/// key of the child, so it breaks when someone returns to a child that is still
/// on its way out: 3, then 5, and quickly 3 again.
class CrossFade extends StatelessWidget {
  const CrossFade({
    super.key,
    required this.duration,
    this.reverseDuration,
    this.switchInCurve = Curves.linear,
    this.switchOutCurve = Curves.linear,
    this.transitionBuilder = fade,
    this.layoutBuilder = AnimatedSwitcher.defaultLayoutBuilder,
    this.child,
  });

  final Duration duration;
  final Duration? reverseDuration;
  final Curve switchInCurve;
  final Curve switchOutCurve;

  /// Must not give what it returns a key.
  final AnimatedSwitcherTransitionBuilder transitionBuilder;
  final AnimatedSwitcherLayoutBuilder layoutBuilder;
  final Widget? child;

  static Widget fade(Widget child, Animation<double> animation) =>
      FadeTransition(opacity: animation, child: child);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: duration,
    reverseDuration: reverseDuration,
    switchInCurve: switchInCurve,
    switchOutCurve: switchOutCurve,
    transitionBuilder: transitionBuilder,
    layoutBuilder: layoutBuilder,
    child: child,
  );
}
