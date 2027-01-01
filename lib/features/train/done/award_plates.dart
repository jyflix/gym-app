import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// New awards, rolling in as plates.
class AwardPlates extends StatelessWidget {
  const AwardPlates({super.key, required this.awards});

  final List<Award> awards;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      spacing: 14,
      children: [
        for (final (i, a) in awards.indexed)
          SpringBuilder(
            from: 0,
            to: 1,
            mass: Mass.kg25,
            delay: Duration(milliseconds: 160 * i),
            builder: (context, v, text) {
              const size = 74.0;
              final away = (1 - v) * 260;
              return Row(
                children: [
                  Transform.translate(
                    offset: Offset(away, 0),
                    child: PlateDisc(
                      plate: k.plate,
                      size: size,
                      turn: away / (math.pi * size),
                      detail: PlateDetail.simple,
                      child: Icon(
                        awardIcon(a),
                        size: size * .44,
                        color: k.plate.onFill,
                      ),
                    ),
                  ),
                  const H(Gap.lg),
                  Expanded(
                    child: Opacity(
                      opacity: ((v - .5) * 2).clamp(0, 1),
                      child: text,
                    ),
                  ),
                ],
              );
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.label, style: KType.title.tint(k.onFloor)),
                const V(3),
                Text(a.rule, style: KType.body.tint(k.onFloorMuted)),
              ],
            ),
          ),
      ],
    );
  }
}

IconData awardIcon(Award a) => switch (a) {
  Award.firstRep => Ph.barbellFill,
  Award.tenVisits => Ph.doorOpenFill,
  Award.fiftyVisits => Ph.armchairFill,
  Award.weekStreak => Ph.calendarCheckFill,
  Award.fourWeeks => Ph.handFistFill,
  Award.twelveWeeks => Ph.linkFill,
  Award.firstRecord => Ph.trendUpFill,
  Award.tenRecords => Ph.vinylRecordFill,
  Award.tonne => Ph.cubeFill,
  Award.tenTonnes => Ph.truckFill,
  Award.earlyBird => Ph.birdFill,
  Award.nightShift => Ph.moonStarsFill,
  Award.classmate => Ph.usersThreeFill,
  Award.bodyweight => Ph.scalesFill,
  Award.doubleBody => Ph.lightningFill,
  Award.fuelled => Ph.forkKnifeFill,
};
