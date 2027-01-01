import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../client/exercise_list.dart';
import '../client/progress_pane.dart';
import '../today/every.dart';
import 'session_actions.dart';
import 'session_hero.dart';
import 'session_phase.dart';

/// Runs a one-to-one from the request to the note afterwards.
class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(gymProvider.select((g) => g.appointment(id)));
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final runs = ref.watch(canProvider(Permission.manageSchedule));
    if (a == null) return const _NotHere();
    if (a.staffId != me && !runs) return _NotYours(session: a);

    final who = ref.watch(gymProvider.select((g) => g.person(a.memberId)));
    final started = ref.watch(sessionClocksProvider.select((c) => c[id]));
    return Every(
      const Duration(minutes: 1),
      builder: (context, t) {
        final phase = phaseOf(a, t, started: started);
        final live =
            phase == SessionPhase.running || phase == SessionPhase.unwritten;
        final coming = live || phase == SessionPhase.ahead;
        return KScreen(
          title: who.name,
          subtitle: a.focus.isEmpty ? a.kind.label : a.focus,
          actions: [
            BarAction(
              Ph.chatCircle,
              'Write to ${who.firstName}',
              () => context.push('/chat/${who.id}'),
            ),
          ],
          hero: SessionHero(
            session: a,
            who: who,
            phase: phase,
            started: started ?? a.start,
          ),
          bottom: phase == SessionPhase.ahead && !sameDay(a.start, t)
              ? null
              : SessionAction(session: a, who: who, phase: phase),
          children: [
            if (phase == SessionPhase.done) _Note(text: a.note),
            _Briefing(session: a, short: phase == SessionPhase.done),
            if (coming || phase == SessionPhase.asked)
              _Workout(memberId: a.memberId),
            if (coming) SessionWayOut(session: a, who: who, started: live),
          ],
        );
      },
    );
  }
}

/// What to know before the first rep: injuries, last session, sessions left.
class _Briefing extends ConsumerWidget {
  const _Briefing({required this.session, required this.short});

  final Appointment session;

  /// Only what matters for planning the next one.
  final bool short;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = session;
    final profile = ref.watch(
      gymProvider.select((g) => g.profileOf(a.memberId)),
    );
    final last = ref.watch(gymProvider.select((g) => lastNoteBefore(g, a)));
    final left = profile.ptCredits;
    return KGroup(
      indent: 70,
      children: [
        if (profile.notes.isNotEmpty && !short)
          _Fact(
            icon: Ph.bandaidsFill,
            tone: Tone.warn,
            label: 'Keep in mind',
            text: profile.notes,
          ),
        if (last != null && !short)
          _Fact(
            icon: Ph.notePencil,
            label: 'Your last note, ${Fmt.ago(last.start)}',
            text: last.note,
          ),
        _Fact(
          icon: Ph.ticketFill,
          label: 'Prepaid sessions',
          text: left == 0 ? 'None left' : '$left left',
        ),
      ],
    );
  }
}

/// One line of the briefing. The text is never cut off.
class _Fact extends StatelessWidget {
  const _Fact({
    required this.icon,
    required this.label,
    required this.text,
    this.tone = Tone.accent,
  });

  final IconData icon;
  final String label;
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          IconWell(icon, tone: tone),
          const H(Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: KType.caption.tint(k.muted)),
                const V(1),
                Text(text, style: KType.strong.tint(k.ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The exercises they know best, one tap from a demonstration.
class _Workout extends ConsumerWidget {
  const _Workout({required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(memberId)));
    final List<PlannedExercise> items;
    if (next == null) {
      final gym = ref.read(gymProvider);
      items = [
        for (final id in mainLifts(gym, memberId, most: 5))
          PlannedExercise(exerciseId: id),
      ];
    } else {
      items = next.day.items;
    }
    if (items.isEmpty) return const SizedBox.shrink();
    return ExerciseList(
      title: next == null ? 'They know these' : '${next.day.name} is next',
      memberId: memberId,
      items: items,
      action: 'Their log',
      onAction: () => context.push('/trainer/client/$memberId?show=history'),
    );
  }
}

/// What the client reads about a finished session.
class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (text.isEmpty) {
      return Text(
        'You left no note for this one.',
        textAlign: TextAlign.center,
        style: KType.body.tint(k.muted),
      );
    }
    return KCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your note', style: KType.label.tint(k.muted)),
          const V(6),
          Text('“$text”', style: KType.body.size(17).tint(k.ink)),
        ],
      ),
    );
  }
}

class _NotHere extends StatelessWidget {
  const _NotHere();

  @override
  Widget build(BuildContext context) => KScreen(
    children: [
      EmptyState(
        title: 'No such session',
        body: 'It may have been removed. Your day shows what is planned.',
        action: 'Back to today',
        onAction: () => context.go('/trainer/today'),
      ),
    ],
  );
}

class _NotYours extends ConsumerWidget {
  const _NotYours({required this.session});

  final Appointment session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final coach = ref.watch(
      gymProvider.select((g) => g.person(session.staffId)),
    );
    return KScreen(
      children: [
        EmptyState(
          title: 'This is ${coach.firstName}\'s session',
          body: 'Only the two of them can open it.',
          action: 'Write to ${coach.firstName}',
          onAction: () => context.push('/chat/${coach.id}'),
        ),
      ],
    );
  }
}
