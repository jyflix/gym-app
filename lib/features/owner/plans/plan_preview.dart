import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../control/parts.dart';
import 'plan_plate.dart';

/// The plan the way new users see it, while it is being changed: the plate grows
/// with the months, and the price rolls.
class PlanPreview extends StatelessWidget {
  const PlanPreview({super.key, required this.plan});

  final Plan plan;

  static const _plate = 132.0;
  static final _themes = <Brightness, ThemeData>{};

  @override
  Widget build(BuildContext context) {
    final brightness = context.k.brightness;
    return Theme(
      // New users see everything in black and white.
      data: _themes[brightness] ??= buildKTheme(Plate.white, brightness),
      child: Builder(builder: _build),
    );
  }

  Widget _build(BuildContext context) {
    final k = context.k;
    final months = math.max(1, plan.months);
    final perMonth = (plan.price / months).round();
    final name = plan.name.trim();
    final line = plan.tagline.trim();
    return Semantics(
      container: true,
      label:
          'Preview: ${name.isEmpty ? 'no name yet' : name}, '
          '${Fmt.money(perMonth)} a month',
      excludeSemantics: true,
      child: Column(
        children: [
          SizedBox(
            height: _plate,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SpringBuilder(
                to: PlanPlate.shareOf(months),
                mass: Mass.kg25,
                builder: (context, share, _) => AnimatedOpacity(
                  duration: Motion.slow,
                  opacity: plan.active ? 1 : .35,
                  child: PlateDisc(
                    plate: Plate.white,
                    size: _plate * share,
                    top: 'KNURL',
                    bottom: Fmt.count(months, 'MONTH', 'MONTHS'),
                    turn: (share - 1) * .6,
                  ),
                ),
              ),
            ),
          ),
          const SteelRail(),
          const V(Gap.md),
          Padding(
            padding: KScreen.pagePadding(context),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        name.isEmpty ? 'Name of the plan' : name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: KType.title
                            .size(23)
                            .tint(name.isEmpty ? k.onFloorMuted : k.onFloor),
                      ),
                    ),
                    AnimatedSize(
                      duration: Motion.base,
                      curve: Motion.move,
                      child: !plan.active
                          ? const Padding(
                              padding: EdgeInsets.only(left: Gap.md),
                              child: StatusTag('Not on sale'),
                            )
                          : plan.popular
                          ? const Padding(
                              padding: EdgeInsets.only(left: Gap.md),
                              child: StatusTag(
                                'Most picked',
                                tone: Tone.accent,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
                const V(6),
                FitLine(
                  height: 56,
                  child: RollingNumber(
                    perMonth,
                    format: Fmt.money,
                    rollIn: false,
                    style: KType.hero.size(56).tint(k.onFloor),
                  ),
                ),
                const V(4),
                Text(
                  months == 1
                      ? 'a month'
                      : 'a month, ${Fmt.money(plan.price)} in total',
                  textAlign: TextAlign.center,
                  style: KType.body.tint(k.onFloorMuted),
                ),
                if (line.isNotEmpty) ...[
                  const V(6),
                  Text(
                    line,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.tint(k.onFloor),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
