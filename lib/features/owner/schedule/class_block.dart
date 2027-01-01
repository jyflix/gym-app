import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/widgets/avatar.dart';
import '../../../data/data.dart';
import 'week_plan.dart';

/// One class in the timetable. The block is its own meter: it is coloured as far
/// as the class usually fills up.
class ClassBlock extends StatelessWidget {
  const ClassBlock({
    super.key,
    required this.planned,
    required this.coach,
    required this.onTap,
  });

  final PlannedClass planned;
  final Person coach;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = planned;
    final fill = c.fill;
    final from = c.slot.minute;
    return LayoutBuilder(
      builder: (context, box) {
        // No room for a second line.
        final low =
            box.maxHeight <
            math.max(52, MediaQuery.textScalerOf(context).scale(38) + 4);
        final narrow = box.maxWidth < 190;
        final full = fill == null ? 'new' : Fmt.percent(fill);
        final name = Text(
          c.type.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: KType.strong.size(15).tint(k.ink),
        );
        final small = KType.caption.size(12.5).tint(k.muted);
        return Padding(
          padding: const EdgeInsets.fromLTRB(3, 0, 3, 3),
          child: Pressable(
            onTap: onTap,
            radius: 12,
            label:
                '${c.type.name}, ${Fmt.minuteOfDay(from)} to ${Fmt.minuteOfDay(from + c.type.minutes)}, with ${coach.firstName}, ${fill == null ? 'new at this time' : 'usually ${Fmt.percent(fill)} full'}',
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: k.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: k.line),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: SpringBuilder(
                        to: (fill ?? 0).clamp(0, 1),
                        mass: Mass.kg25,
                        builder: (context, v, _) => FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: v.clamp(0, 1),
                          child: ColoredBox(color: k.accentSoft),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 11),
                        child: low
                            ? Row(
                                children: [
                                  Expanded(child: name),
                                  const H(6),
                                  Text(full, style: small),
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        name,
                                        Text(
                                          '${coach.firstName}, ${fill == null ? 'new' : '$full full'}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: small,
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!narrow) ...[
                                    const H(8),
                                    ExcludeSemantics(
                                      child: PersonAvatar(
                                        look: coach.look,
                                        size: 32,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
