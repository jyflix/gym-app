import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'progress_numbers.dart';

/// What a lift looks like when it is loaded: a small bar with its real plates.
/// Lifts without a bar show the kit they use.
class MiniBar extends StatelessWidget {
  const MiniBar(this.lift, {super.key, this.width = 104, this.height = 36});

  final Lift lift;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (lift.exercise.isBarbell) {
      return ExcludeSemantics(
        child: SizedBox(
          width: width,
          child: Barbell(
            perSide: loadBar(lift.best.kg).perSide,
            height: height,
          ),
        ),
      );
    }
    return Icon(
      switch (lift.exercise.kit) {
        Kit.bodyweight => Ph.personArmsSpreadFill,
        Kit.cardio => Ph.heartbeatFill,
        _ => Ph.barbellFill,
      },
      size: 24,
      color: k.faint,
    );
  }
}
