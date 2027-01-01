import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../data/data.dart';
import 'date_sheet.dart';
import 'schedule_words.dart';
import 'week_plan.dart';

/// What the owner wants to do with a weekly class.
enum ClassAct { change, remove }

/// Everything about one weekly class: how full it usually is and its next dates.
Future<ClassAct?> showClass(BuildContext context, String slotId) =>
    showKSheet<ClassAct>(context, builder: (_) => _ClassSheet(slotId));

class _ClassSheet extends ConsumerWidget {
  const _ClassSheet(this.slotId);

  final String slotId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.slots));
    ref.watch(gymProvider.select((g) => g.sessions));
    final may = ref.watch(canProvider(Permission.manageSchedule));
    final g = ref.read(gymProvider);
    final c = WeekPlan.of(g).byId(slotId);
    if (c == null) {
      return Text(
        'This class is no longer in the timetable.',
        style: KType.body.tint(k.muted),
      );
    }
    final t = now();
    final dates = [
      for (final s in g.sessions)
        if (s.slotId == slotId && s.start.isAfter(t)) s,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Top(planned: c, coach: g.person(c.slot.trainerId)),
        const V(Gap.xl),
        SectionTitle('Next dates'),
        const V(Gap.sm),
        if (dates.isEmpty)
          Text(
            'No dates in the next two weeks.',
            style: KType.body.tint(k.muted),
          )
        else
          KGroup(
            children: [
              for (final s in dates)
                KRow(
                  title: Fmt.date(s.start),
                  subtitle: _about(g, s, c.slot),
                  subtitleLines: 2,
                  trailing: s.isCancelled
                      ? const StatusTag('Cancelled', tone: Tone.bad)
                      : null,
                  onTap: may && !s.isCancelled && s.isOpenAt(t)
                      ? () => showDate(context, s.id)
                      : null,
                ),
            ],
          ),
        if (may) ...[
          const V(Gap.xl),
          KButton(
            'Change this class',
            icon: Ph.pencilSimple,
            expand: true,
            onPressed: () => Navigator.pop(context, ClassAct.change),
          ),
          const V(Gap.sm),
          KButton(
            'Take it out of the timetable',
            kind: KButtonKind.ghost,
            expand: true,
            onPressed: () => Navigator.pop(context, ClassAct.remove),
          ),
        ],
      ],
    );
  }

  static String _about(GymState g, ClassSession s, ClassSlot slot) {
    final booked = s.booked.isEmpty
        ? 'Nobody booked yet'
        : '${s.booked.length} of ${s.capacity} booked';
    final waiting = s.waitlist.isEmpty ? '' : ', ${s.waitlist.length} waiting';
    final other = s.trainerId == slot.trainerId
        ? ''
        : ', with ${g.person(s.trainerId).firstName}';
    return '$booked$waiting$other';
  }
}

/// The class on the floor, with its usual crowd as the big number.
class _Top extends StatelessWidget {
  const _Top({required this.planned, required this.coach});

  final PlannedClass planned;
  final Person coach;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final c = planned;
    final fill = c.fill;
    return FloorCard(
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.sm, Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: Gap.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FlexText(c.type.name, style: KType.title.tint(k.onFloor)),
                const V(3),
                Text(
                  '${dayName(c.slot.weekday)}s at ${Fmt.minuteOfDay(c.slot.minute)} with ${coach.firstName}',
                  style: KType.body.tint(k.onFloorMuted),
                ),
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (fill != null)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RollingNumber(
                          (fill * 100).round(),
                          format: (v) => '${v.round()}%',
                          style: KType.hero.size(54).tint(k.onFloor),
                          semanticLabel: 'Usually ${Fmt.percent(fill)} full',
                        ),
                      ),
                    Text(
                      fill == null
                          ? 'No date has passed at this time yet, so there is nothing to compare.'
                          : 'of spots taken on average, from ${Fmt.count(c.dates, 'date')}',
                      style: KType.caption.size(13.5).tint(k.onFloorMuted),
                    ),
                  ],
                ),
              ),
              ExcludeSemantics(
                child: SizedBox(
                  width: 150,
                  child: ExerciseFigure(
                    c.type.motion,
                    height: 140,
                    showFloor: false,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
