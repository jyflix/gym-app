import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../today/every.dart';
import 'class_day.dart';
import 'next_class.dart';

/// Whose classes the week shows.
enum _Whose {
  yours('Yours'),
  club('Whole club');

  const _Whose(this.label);

  final String label;
}

/// A trainer's classes, day by day. The next one is on top, ready to open.
class TrainerClassesScreen extends ConsumerStatefulWidget {
  const TrainerClassesScreen({super.key});

  @override
  ConsumerState<TrainerClassesScreen> createState() =>
      _TrainerClassesScreenState();
}

class _TrainerClassesScreenState extends ConsumerState<TrainerClassesScreen> {
  _Whose _whose = _Whose.yours;
  int _days = 7;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    ref.watch(gymProvider.select((g) => g.sessions));
    return Every(
      const Duration(minutes: 1),
      builder: (context, t) => _page(context, me, t),
    );
  }

  Widget _page(BuildContext context, String me, DateTime t) {
    final sessions = ref.read(gymProvider).sessions;
    final next = sessions
        .where(
          (s) =>
              s.trainerId == me &&
              (s.status == SessionStatus.live ||
                  s.status == SessionStatus.scheduled && s.end.isAfter(t)),
        )
        .firstOrNull;
    final club = _whose == _Whose.club;
    final coming = [
      for (var i = 0; i < _days; i++) DateTime(t.year, t.month, t.day + i),
    ];
    final week = weekOf(t);
    final earlier = [
      for (final s in sessions)
        if (s.trainerId == me &&
            !s.isCancelled &&
            !s.start.isBefore(week) &&
            s.start.isBefore(dayOf(t)))
          s,
    ];
    final ahead = sessions
        .where(
          (s) =>
              s.trainerId == me &&
              s.status == SessionStatus.scheduled &&
              s.end.isAfter(t) &&
              daysBetween(t, s.start) < 7,
        )
        .length;
    return KScreen(
      title: 'Classes',
      subtitle: ahead == 0
          ? 'Nothing in the next seven days.'
          : '${Fmt.count(ahead, 'class', 'classes')} in the next seven days.',
      leading: const MeButton(),
      actions: [
        BarAction(
          Ph.timer,
          'Interval timer',
          () => context.push('/trainer/timer'),
        ),
        bell(context, ref),
      ],
      hero: next == null ? const NoClasses() : NextClass(session: next, t: t),
      children: [
        KSegmented<_Whose>(
          options: _Whose.values,
          value: _whose,
          labelOf: (w) => w.label,
          onChanged: (w) => setState(() => _whose = w),
        ),
        for (final day in coming)
          ClassDay(
            key: ValueKey(day),
            title: Fmt.day(day),
            sessions: [
              for (final s in sessions)
                if (sameDay(s.start, day)) s,
            ],
            me: me,
            club: club,
          ),
        if (_days == 7)
          Center(
            child: KButton(
              'Show the week after',
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              onPressed: () => setState(() => _days = 14),
            ),
          ),
        if (earlier.isNotEmpty)
          ClassDay(
            title: 'Earlier this week',
            sessions: earlier,
            me: me,
            club: false,
            showsDay: true,
          ),
      ],
    );
  }
}
