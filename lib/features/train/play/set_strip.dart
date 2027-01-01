import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../active_workout.dart';

/// The whole workout in one line: a pip for every set, grouped by exercise.
/// Tap a group to go there.
class SetStrip extends StatelessWidget {
  const SetStrip({super.key, required this.workout, required this.onTap});

  /// Enough for a thumb. The pips are much smaller.
  static const height = 44.0;

  final ActiveWorkout workout;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      for (final (i, item) in workout.items.indexed)
        Expanded(
          flex: item.sets.length,
          child: Pressable(
            onTap: () => onTap(i),
            selected: i == workout.at,
            haptic: Haptic.select,
            scale: .94,
            radius: 8,
            label: item.skipped
                ? '${item.exercise.name}, skipped'
                : '${item.exercise.name}, ${item.setsDone} of ${Fmt.count(item.sets.length, 'set')} done',
            child: SizedBox(
              height: height,
              child: Row(
                spacing: 3,
                children: [
                  for (final (s, set) in item.sets.indexed)
                    Expanded(
                      child: _Pip(
                        done: set.isDone,
                        up: i == workout.at && s == item.next,
                        here: i == workout.at,
                        skipped: item.skipped,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _Pip extends StatelessWidget {
  const _Pip({
    required this.done,
    required this.up,
    required this.here,
    required this.skipped,
  });

  final bool done;

  /// This is the set to do now.
  final bool up;

  /// Belongs to the exercise on screen.
  final bool here;
  final bool skipped;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final empty = k.onFloor.withValues(alpha: skipped ? .1 : .24);
    return SpringBuilder(
      to: here ? 8 : 5,
      mass: Mass.kg5,
      builder: (context, height, _) => SpringBuilder(
        to: done ? 1 : 0,
        mass: Mass.kg15,
        builder: (context, v, _) => Container(
          height: height.clamp(2, 12),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: up ? k.onFloor : empty,
            borderRadius: BorderRadius.circular(4),
          ),
          child: FractionallySizedBox(
            widthFactor: v.clamp(0, 1),
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: k.floorAccent,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
