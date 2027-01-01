import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../today/words.dart';
import 'exercise_list.dart';
import 'program_sheet.dart';

/// What the client trains by, what comes next, and when you meet.
class PlanPane extends ConsumerWidget {
  const PlanPane({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(who.id)));
    final done = ref.watch(
      gymProvider.select((g) => g.assignments[who.id]?.done ?? 0),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.xl,
      children: [
        if (next == null)
          _NoProgram(who: who)
        else ...[
          _ProgramCard(
            who: who,
            program: next.program,
            week: next.week,
            index: next.index,
            done: done,
          ),
          if (done < next.program.weeks * next.program.days.length)
            ExerciseList(
              title: '${next.day.name} is next',
              memberId: who.id,
              items: next.day.items,
            ),
        ],
        _Meetings(who: who),
      ],
    );
  }
}

/// The programme as a bar: every finished week is a plate on each side. A new
/// programme takes them all off again.
class _ProgramCard extends ConsumerWidget {
  const _ProgramCard({
    required this.who,
    required this.program,
    required this.week,
    required this.index,
    required this.done,
  });

  final Person who;
  final Program program;
  final int week;

  /// The day that is up next.
  final int index;

  /// Workouts finished since it started.
  final int done;

  static const _mostPlates = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final writes = ref.watch(canProvider(Permission.writePrograms));
    final days = program.days;
    final full = done >= program.weeks * days.length;
    final weeks = full ? program.weeks : done ~/ days.length;
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(program.name, style: KType.title.tint(k.ink)),
                    const V(2),
                    Text(
                      full
                          ? 'All ${Fmt.count(program.weeks, 'week')} done'
                          : 'Week $week of ${program.weeks}',
                      style: KType.body.tint(k.muted),
                    ),
                  ],
                ),
              ),
              if (writes) ...[
                const H(Gap.sm),
                KButton(
                  'Change',
                  kind: KButtonKind.tonal,
                  size: KButtonSize.small,
                  onPressed: () => giveProgram(context, ref, who),
                ),
              ],
            ],
          ),
          const V(Gap.lg),
          Barbell(
            perSide: List.filled(weeks.clamp(0, _mostPlates), 10),
            colors: List.filled(weeks.clamp(0, _mostPlates), k.plate),
            height: 82,
            delay: const Duration(milliseconds: 260),
          ),
          const V(Gap.lg),
          if (full)
            Text(
              '${who.firstName} did every workout. Time for something new.',
              style: KType.body.tint(k.ink),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (i, d) in days.indexed)
                  _DayTag(name: d.name, done: i < index, next: i == index),
              ],
            ),
        ],
      ),
    );
  }
}

/// One day of this week: ticked, up next, or still to come.
class _DayTag extends StatelessWidget {
  const _DayTag({required this.name, required this.done, required this.next});

  final String name;
  final bool done;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label:
          '$name, ${done
              ? 'done'
              : next
              ? 'next'
              : 'later this week'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: next ? k.accent : k.sunken,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (done) ...[
              Icon(Ph.check, size: 13, color: k.accentInk),
              const H(5),
            ],
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: KType.label
                    .size(13)
                    .tint(
                      next
                          ? k.onAccent
                          : done
                          ? k.ink
                          : k.muted,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sessions with this trainer that are still to come.
class _Meetings extends ConsumerWidget {
  const _Meetings({required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    ref.watch(gymProvider.select((g) => g.appointments));
    final credits = ref.watch(
      gymProvider.select((g) => g.profileOf(who.id).ptCredits),
    );
    final t = now();
    final ahead = [
      for (final a in ref.read(gymProvider).appointmentsFor(who.id))
        if (a.staffId == me && a.isOpen && a.end.isAfter(t)) a,
    ];
    return Section(
      title: 'When you meet',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ahead.isNotEmpty) ...[
            KGroup(
              children: [
                for (final a in ahead.take(4))
                  KRow(
                    title: Fmt.dayTime(a.start),
                    subtitle: a.focus.isEmpty ? a.kind.label : a.focus,
                    trailing: a.status == AppointmentStatus.requested
                        ? const StatusTag('Wants an answer', tone: Tone.warn)
                        : null,
                    showCaret: true,
                    onTap: () => context.push('/trainer/session/${a.id}'),
                  ),
              ],
            ),
            const V(Gap.md),
          ],
          Text(
            sentence(
              [
                if (ahead.isEmpty) 'nothing planned yet.',
                credits == 0
                    ? 'No prepaid sessions left.'
                    : '${Fmt.count(credits, 'prepaid session')} left.',
              ].join(' '),
            ),
            style: KType.caption.size(14).tint(k.muted),
          ),
        ],
      ),
    );
  }
}

class _NoProgram extends ConsumerWidget {
  const _NoProgram({required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final writes = ref.watch(canProvider(Permission.writePrograms));
    return KCard(
      child: EmptyState(
        title: 'No programme yet',
        body: writes
            ? 'Pick one that fits, or write one for ${who.firstName}.'
            : 'Someone who writes programmes can give ${who.firstName} one.',
        action: writes ? 'Pick a programme' : null,
        onAction: () => giveProgram(context, ref, who),
      ),
    );
  }
}
