import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Grows and shrinks along with its child. Jumps for people who asked for less
/// motion.
class SmoothSize extends StatelessWidget {
  const SmoothSize({
    super.key,
    required this.child,
    this.duration = Motion.slow,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final Duration duration;

  /// The edge that stays where it is.
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Motion.reduced(context)
      // An AnimatedSize without a duration would throw while it is laid out.
      ? child
      : AnimatedSize(
          duration: duration,
          curve: Motion.move,
          alignment: alignment,
          child: child,
        );
}
