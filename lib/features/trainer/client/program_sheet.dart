import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// Lets a trainer give [member] a programme, or go and write a new one.
Future<void> giveProgram(
  BuildContext context,
  WidgetRef ref,
  Person member,
) async {
  final router = GoRouter.of(context);
  final picked = await showKSheet<_Pick>(
    context,
    title: 'A programme for ${member.firstName}',
    builder: (_) => _ProgramList(member: member),
  );
  if (picked == null || !context.mounted) return;
  final program = picked.program;
  if (program == null) {
    router.push('/trainer/program/new?for=${member.id}');
    return;
  }
  final gym = ref.read(gymProvider);
  final running = gym.assignments[member.id];
  final old = gym.programOf(member.id);
  final half =
      running != null &&
      old != null &&
      running.done > 0 &&
      running.done < old.weeks * old.days.length;
  if (half) {
    final yes = await confirmSheet(
      context,
      title: 'Start over with ${program.name}?',
      body:
          '${member.firstName} is in the middle of ${old.name}. The new programme starts at week 1. Their past workouts stay.',
      confirm: 'Switch programme',
      cancel: 'Keep ${old.name}',
      destructive: false,
    );
    if (!yes || !context.mounted) return;
  }
  attempt(
    context,
    () => ref.read(gymProvider.notifier).assignProgram(member.id, program.id),
    done: '${member.firstName} starts ${program.name}',
  );
}

/// What was tapped. A null programme means "write a new one".
typedef _Pick = ({Program? program});

/// Programmes this member can have, the best fit first.
List<Program> programsByFit(GymState g, String memberId) {
  final p = g.profileOf(memberId);
  int fit(Program x) =>
      (x.forMember == memberId ? 4 : 0) +
      (x.goal == p.goal ? 2 : 0) +
      (x.level == p.level ? 1 : 0);
  final all = g.programsFor(memberId);
  return [...all]..sort((a, b) {
    final by = fit(b).compareTo(fit(a));
    return by != 0 ? by : all.indexOf(a).compareTo(all.indexOf(b));
  });
}

class _ProgramList extends ConsumerWidget {
  const _ProgramList({required this.member});

  final Person member;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final gym = ref.read(gymProvider);
    final profile = gym.profileOf(member.id);
    final current = gym.programOf(member.id);
    final done = gym.assignments[member.id]?.done ?? 0;
    // Someone who finished a programme may do it again.
    final running =
        current != null && done < current.weeks * current.days.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        for (final p in programsByFit(gym, member.id))
          KCard(
            onTap: p.id == current?.id && running
                ? null
                : () => Navigator.pop<_Pick>(context, (program: p)),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: KType.heading.tint(k.ink)),
                      const V(3),
                      Text(
                        '${p.goal.label}, ${Fmt.count(p.days.length, 'day')} a week for ${Fmt.count(p.weeks, 'week')}',
                        style: KType.caption.tint(k.muted),
                      ),
                    ],
                  ),
                ),
                const H(Gap.md),
                if (p.id == current?.id)
                  StatusTag(running ? 'Has it now' : 'Just finished')
                else if (p.forMember == member.id)
                  StatusTag('For ${member.firstName}', tone: Tone.accent)
                else if (p.goal == profile.goal)
                  const StatusTag('Fits the goal', tone: Tone.accent)
                else
                  Icon(Ph.caretRight, size: 16, color: k.faint),
              ],
            ),
          ),
        KButton(
          'Write a new one',
          icon: Ph.pencilSimpleLine,
          kind: KButtonKind.tonal,
          expand: true,
          onPressed: () => Navigator.pop<_Pick>(context, (program: null)),
        ),
      ],
    );
  }
}
