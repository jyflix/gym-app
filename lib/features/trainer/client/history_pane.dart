import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// What happened so far, newest first: workouts with their records and sessions
/// with what was written down.
class HistoryPane extends ConsumerStatefulWidget {
  const HistoryPane({super.key, required this.who});

  final Person who;

  @override
  ConsumerState<HistoryPane> createState() => _HistoryPaneState();
}

class _HistoryPaneState extends ConsumerState<HistoryPane> {
  static const _step = 10;
  int _shown = _step;

  @override
  Widget build(BuildContext context) {
    final who = widget.who;
    ref.watch(gymProvider.select((g) => g.workouts));
    ref.watch(gymProvider.select((g) => g.appointments));
    final gym = ref.read(gymProvider);
    final past = <(DateTime, Object)>[
      for (final w in gym.workoutsOf(who.id)) (w.start, w),
      for (final a in gym.appointmentsFor(who.id))
        if (a.status == AppointmentStatus.done ||
            a.status == AppointmentStatus.missed)
          (a.start, a),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    if (past.isEmpty) {
      return KCard(
        child: EmptyState(
          title: 'Nothing here yet',
          body:
              'Workouts and sessions show up here as soon as ${who.firstName} has done one.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KGroup(
          indent: 70,
          children: [
            for (final (_, entry) in past.take(_shown))
              switch (entry) {
                WorkoutLog() => _WorkoutRow(log: entry),
                Appointment() => _MeetingRow(
                  meeting: entry,
                  coach: gym.person(entry.staffId),
                ),
                _ => const SizedBox.shrink(),
              },
          ],
        ),
        if (past.length > _shown) ...[
          const V(Gap.md),
          KButton(
            'Show earlier',
            kind: KButtonKind.tonal,
            expand: true,
            onPressed: () => setState(() => _shown += _step),
          ),
        ],
      ],
    );
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.log});

  final WorkoutLog log;

  @override
  Widget build(BuildContext context) => KRow(
    title: log.name,
    subtitle: [
      Fmt.minutes(log.minutes),
      if (log.volume > 0) Fmt.volume(log.volume),
    ].join(', '),
    leading: _DayMark(day: log.start),
    trailing: log.records == 0
        ? null
        : StatusTag(
            Fmt.count(log.records, 'record'),
            icon: Ph.medalFill,
            tone: Tone.accent,
          ),
    showCaret: true,
    onTap: () => showWorkout(context, log),
  );
}

class _MeetingRow extends ConsumerWidget {
  const _MeetingRow({required this.meeting, required this.coach});

  final Appointment meeting;
  final Person coach;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = meeting;
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final mine = a.staffId == me;
    final missed = a.status == AppointmentStatus.missed;
    return KRow(
      title: a.focus.isEmpty ? a.kind.label : a.focus,
      subtitle: [
        'With ${mine ? 'you' : coach.firstName}${missed ? ', did not show up' : ''}',
        if (a.note.isNotEmpty) '“${a.note}”',
      ].join('\n'),
      subtitleLines: 5,
      leading: _DayMark(day: a.start, together: true),
      onTap: mine ? () => context.push('/trainer/session/${a.id}') : null,
    );
  }
}

/// The date as it stands on a wall calendar. Coloured when they had company.
class _DayMark extends StatelessWidget {
  const _DayMark({required this.day, this.together = false});

  final DateTime day;
  final bool together;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: Fmt.day(day),
      excludeSemantics: true,
      child: Container(
        width: 42,
        height: 46,
        decoration: BoxDecoration(
          color: together ? k.accentSoft : k.sunken,
          borderRadius: BorderRadius.circular(12),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${day.day}',
                textScaler: TextScaler.noScaling,
                style: KType.figure
                    .size(18)
                    .tint(together ? k.accentInk : k.ink),
              ),
              const V(1),
              Text(
                Fmt.shortMonth(day),
                textScaler: TextScaler.noScaling,
                style: KType.micro.tint(together ? k.accentInk : k.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Every set of one workout, by exercise.
Future<void> showWorkout(BuildContext context, WorkoutLog log) =>
    showKSheet<void>(
      context,
      title: log.name,
      subtitle: '${Fmt.date(log.start)}, ${Fmt.minutes(log.minutes)}',
      builder: (context) => _Sets(log: log),
    );

class _Sets extends StatelessWidget {
  const _Sets({required this.log});

  final WorkoutLog log;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.md,
      children: [
        if (log.note.isNotEmpty)
          Text('“${log.note}”', style: KType.body.tint(k.ink)),
        for (final id in log.exerciseIds)
          KCard(
            onTap: () {
              final router = GoRouter.of(context);
              Navigator.pop(context);
              router.push('/exercise/$id');
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(exerciseById(id).name, style: KType.strong.tint(k.ink)),
                const V(Gap.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in log.sets)
                      if (s.exerciseId == id)
                        StatusTag(
                          setText(s),
                          icon: s.record ? Ph.medalFill : null,
                          tone: s.record ? Tone.accent : Tone.neutral,
                        ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}
