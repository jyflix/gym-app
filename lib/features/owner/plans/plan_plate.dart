import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// A plan as a plate. The longer it runs, the bigger it is.
class PlanPlate extends StatelessWidget {
  const PlanPlate({super.key, required this.plan, this.size = 54});

  final Plan plan;

  /// Of a plan that runs for a year.
  final double size;

  /// Share of the biggest plate. The same as in the app of new users.
  static double shareOf(int months) =>
      .56 + .44 * math.sqrt(((months - 1) / 11).clamp(0, 1));

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final share = shareOf(plan.months);
    return SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Opacity(
          opacity: plan.active ? 1 : .4,
          child: PlateDisc(
            plate: plan.active ? k.plate : Plate.steel,
            size: size * share,
            detail: PlateDetail.simple,
            child: MediaQuery.withNoTextScaling(
              child: Text(
                '${plan.months}',
                style: KType.figure
                    .size(size * share * .36)
                    .tint(plan.active ? k.plate.onFill : Plate.steel.onFill),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
