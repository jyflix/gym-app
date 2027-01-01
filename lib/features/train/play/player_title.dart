import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../active_workout.dart';

/// What to do now and how it went last time.
class PlayerTitle extends ConsumerWidget {
  const PlayerTitle({
    super.key,
    required this.workout,
    required this.size,
    required this.resting,
    required this.waiting,
  });

  final ActiveWorkout? workout;

  /// Of the exercise's name.
  final double size;

  /// The set shown is the one after the break.
  final bool resting;

  /// A timed set is about to start.
  final bool waiting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final w = workout;
    if (w == null) return const SizedBox.shrink();
    final (name, state, more) = _words(ref, w);
    final item = w.item;
    // During a break the plate needs the room more.
    final note = resting || w.isComplete || item == null || item.isOver
        ? ''
        : item.note;
    return Padding(
      padding: EdgeInsets.only(top: size * .4, bottom: size * .2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: AnimatedSwitcher(
              duration: Motion.slow,
              reverseDuration: const Duration(milliseconds: 120),
              switchInCurve: Motion.enter,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(.06, 0),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              child: SizedBox(
                key: ValueKey(name),
                width: double.infinity,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    name,
                    maxLines: 1,
                    style: KType.display.size(size).tint(k.onFloor),
                  ),
                ),
              ),
            ),
          ),
          const V(4),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: state,
                  style: KType.strong.size(16.5).tint(k.onFloor),
                ),
                if (more.isNotEmpty) TextSpan(text: '  $more'),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: KType.body.size(16).tint(k.onFloorMuted),
          ),
          if (note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: KType.body.size(16).tint(k.floorAccent),
              ),
            ),
        ],
      ),
    );
  }

  (String name, String state, String more) _words(
    WidgetRef ref,
    ActiveWorkout w,
  ) {
    if (w.isComplete) {
      return (
        'That was everything',
        Fmt.count(w.setsDone, 'set'),
        'in ${Fmt.minutes(w.elapsed(w.lastSetAt ?? now()).inMinutes.clamp(1, 999))}',
      );
    }
    final item = w.item;
    if (item == null) return (w.name, 'Add exercises as you go', '');
    final e = item.exercise;
    final next = item.next;
    if (item.skipped) return (e.name, 'Skipped', '');
    if (next == null) {
      return (e.name, 'All ${Fmt.count(item.sets.length, 'set')} done', '');
    }
    if (waiting) return (e.name, 'Get into position', '');
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    ref.watch(gymProvider.select((g) => g.workouts));
    final last = ref.read(gymProvider).lastSets(me, e.id);
    final then = last.isEmpty ? null : last[next.clamp(0, last.length - 1)];
    final set = item.sets.length == 1
        ? 'one set'
        : 'set ${next + 1} of ${item.sets.length}';
    return (
      e.name,
      resting ? 'Next, $set' : set[0].toUpperCase() + set.substring(1),
      then == null
          ? 'Your first time. ${e.isLoaded ? 'Start light' : 'Take it easy'}.'
          : 'Last time ${e.setWords(then.kg, then.reps)}',
    );
  }
}
