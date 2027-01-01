import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'schedule_words.dart';
import 'week_plan.dart';
import 'week_stack.dart';

/// The whole week at a glance, and the way to a day: seven lanes with a plate
/// for every class. The brighter a plate, the fuller the class. The frame glides
/// along while the big lanes below are swiped.
class WeekWall extends StatelessWidget {
  const WeekWall({
    super.key,
    required this.plan,
    required this.keyOf,
    required this.page,
    required this.day,
    required this.today,
    required this.onDay,
  });

  final WeekPlan plan;
  final String Function(String id) keyOf;

  /// Where the lanes below are, 0 for Monday. Moves while they are swiped.
  final ValueListenable<double> page;

  /// The day that is open, 1 for Monday.
  final int day;
  final int today;
  final ValueChanged<int> onDay;

  static const _letters = 30.0;
  static const _lane = 124.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SizedBox(
      height: _letters + _lane,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth / 7;
          return Stack(
            children: [
              ValueListenableBuilder(
                valueListenable: page,
                builder: (context, at, child) => Positioned(
                  left: at.clamp(0, 6) * w,
                  top: 0,
                  bottom: 0,
                  width: w,
                  child: child ?? const SizedBox.shrink(),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: k.floorRaised,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: k.onFloor.withValues(alpha: .28),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: _letters,
                bottom: 8,
                child: RepaintBoundary(
                  child: ExcludeSemantics(
                    child: WeekStack(
                      classes: plan.classes,
                      keyOf: keyOf,
                      day: w,
                      minute: (_lane - 8) / (dayTo - dayFrom),
                      builder: (context, c) => Padding(
                        padding: EdgeInsets.fromLTRB(
                          c.place.left % 1 == 0 ? w * .16 : 1,
                          0,
                          (c.place.right - c.place.right.round()).abs() < .001
                              ? w * .16
                              : 1,
                          1.2,
                        ),
                        child: AnimatedContainer(
                          duration: Motion.slow,
                          decoration: BoxDecoration(
                            color: Color.lerp(
                              k.onFloor.withValues(alpha: .2),
                              k.floorAccent,
                              c.fill ?? 0,
                            ),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var d = 1; d <= 7; d++)
                    Expanded(
                      child: Pressable(
                        onTap: () => onDay(d),
                        selected: d == day,
                        haptic: Haptic.select,
                        scale: .94,
                        radius: 12,
                        label:
                            '${dayName(d)}, ${Fmt.count(plan.on(d).length, 'class', 'classes')}',
                        child: SizedBox(
                          height: _letters + _lane,
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              height: _letters,
                              child: Center(
                                child: Text(
                                  dayName(d)[0],
                                  textScaler: TextScaler.noScaling,
                                  style: KType.label.tint(
                                    d == today
                                        ? k.floorAccent
                                        : d == day
                                        ? k.onFloor
                                        : k.onFloorMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
