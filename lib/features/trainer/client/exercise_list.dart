import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Exercises with their targets and what this member managed last time. Opens
/// the demonstration of each.
class ExerciseList extends ConsumerWidget {
  const ExerciseList({
    super.key,
    required this.title,
    required this.memberId,
    required this.items,
    this.action,
    this.onAction,
  });

  final String title;
  final String memberId;
  final List<PlannedExercise> items;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sees = ref.watch(canProvider(Permission.viewProgress));
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    return Section(
      title: title,
      action: sees ? action : null,
      onAction: onAction,
      child: KGroup(
        children: [
          for (final item in items)
            KRow(
              title: exerciseById(item.exerciseId).name,
              subtitle: targetText(item),
              trailing: sees
                  ? _LastTime(sets: gym.lastSets(memberId, item.exerciseId))
                  : null,
              onTap: () => context.push('/exercise/${item.exerciseId}'),
            ),
        ],
      ),
    );
  }
}

/// "4 sets of 6 at 72.5 kg".
String targetText(PlannedExercise e) {
  final x = exerciseById(e.exerciseId);
  final reps = x.timed ? '${e.reps} seconds' : '${e.reps}';
  return '${Fmt.count(e.sets, 'set')} of $reps${e.kg > 0 ? ' at ${Fmt.kg(e.kg)}' : ''}';
}

/// The best set of the last workout that had this exercise.
LoggedSet? bestOf(List<LoggedSet> sets) =>
    sets.isEmpty ? null : sets.reduce((a, b) => beats(b, a) ? b : a);

class _LastTime extends StatelessWidget {
  const _LastTime({required this.sets});

  final List<LoggedSet> sets;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final best = bestOf(sets);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          best == null ? 'New' : setText(best),
          style: KType.label.size(13.5).tint(best == null ? k.muted : k.ink),
        ),
        if (best != null)
          Text('last time', style: KType.micro.weight(480).tint(k.muted)),
      ],
    );
  }
}
