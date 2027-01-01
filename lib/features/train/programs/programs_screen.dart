import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../exercise/fold.dart';
import 'program_card.dart';
import 'program_facts.dart';
import 'spotlight.dart';

/// Programmes to follow: the current one, then what suits the member best.
class ProgramsScreen extends ConsumerStatefulWidget {
  const ProgramsScreen({super.key});

  @override
  ConsumerState<ProgramsScreen> createState() => _ProgramsScreenState();
}

class _ProgramsScreenState extends ConsumerState<ProgramsScreen> {
  Goal? _goal;

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider.select((p) => p?.id));
    if (me == null) return const SizedBox.shrink();
    ref
      ..watch(gymProvider.select((g) => g.programs))
      ..watch(gymProvider.select((g) => g.assignments[me]))
      ..watch(gymProvider.select((g) => g.profiles[me]));
    final gym = ref.read(gymProvider);
    final current = gym.programOf(me);
    final others = suggestionsFor(gym, me);
    final goals = [
      null,
      for (final g in Goal.values)
        if (others.any((s) => s.program.goal == g)) g,
    ];
    final goal = goals.contains(_goal) ? _goal : null;
    return Spotlight(
      child: KScreen(
        title: 'Programmes',
        subtitle: current == null
            ? 'Pick one and every workout is planned for you.'
            : null,
        gap: Gap.lg,
        children: [
          if (current != null) CurrentProgramCard(memberId: me),
          if (goals.length > 2)
            Bleed(
              child: ChipBar<Goal?>(
                padding: KScreen.pagePadding(context),
                options: goals,
                value: goal,
                labelOf: (g) => g?.label ?? 'All goals',
                onChanged: (g) => setState(() => _goal = g),
              ),
            ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (:program, :why)) in others.indexed)
                Fold(
                  key: ValueKey(program.id),
                  open: goal == null || program.goal == goal,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: ProgramCard(
                      program: program,
                      tag: i == 0 ? why : null,
                    ),
                  ),
                ),
              KGroup(
                children: [
                  KRow(
                    title: 'One written for you',
                    subtitle: 'Ask a coach to plan around your week.',
                    leading: const IconWell(
                      Ph.clipboardTextFill,
                      tone: Tone.accent,
                    ),
                    onTap: () => context.push('/member/trainers'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
