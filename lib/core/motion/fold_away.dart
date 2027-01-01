import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Folds its child down to nothing along one axis and back. [amount] is 0 for
/// gone and 1 for its full size, a spring may go past that.
///
/// What is folded away stays alive, but a screen reader no longer finds it.
/// That is also a must: Flutter's semantics throw when a page opens on top of
/// one that holds a node of no size.
class FoldAway extends StatelessWidget {
  const FoldAway({
    super.key,
    required this.amount,
    this.axis = Axis.vertical,
    this.alignment = Alignment.topCenter,
    this.clipper,
    required this.child,
  });

  final double amount;
  final Axis axis;

  /// The edge of the child that stays in sight.
  final AlignmentGeometry alignment;
  final CustomClipper<Rect>? clipper;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final factor = math.max(0.0, amount);
    return ExcludeSemantics(
      excluding: factor < .02,
      child: ClipRect(
        clipper: clipper,
        child: Align(
          alignment: alignment,
          widthFactor: axis == Axis.horizontal ? factor : null,
          heightFactor: axis == Axis.vertical ? factor : null,
          child: child,
        ),
      ),
    );
  }
}
