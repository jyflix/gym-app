import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../domain/domain.dart';
import '../active_workout.dart';
import '../plates/bar_load.dart';
import '../plates/loaded_bar.dart';
import 'countdown.dart';
import 'dial.dart';
import 'floor_button.dart';
import 'smooth_size.dart';

/// The numbers of the set that is up: kilos, reps, and the bar they belong to.
/// When an exercise is over it lists what was done instead.
class LoadPanel extends ConsumerWidget {
  const LoadPanel({
    super.key,
    required this.workout,
    required this.dialHeight,
    required this.hold,
    required this.onOpenSets,
    this.brief = false,
  });

  final ActiveWorkout? workout;
  final double dialHeight;

  /// Says the numbers in one line instead, to leave room for the plate on small
  /// phones.
  final bool brief;

  /// Runs while a timed set is counted.
  final Countdown hold;

  /// Opens the overview.
  final VoidCallback onOpenSets;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = workout;
    if (w == null) return const SizedBox.shrink();
    final item = w.item;
    final Widget child;
    if (item == null || w.isComplete) {
      child = const SizedBox(width: double.infinity, height: 14);
    } else if (item.isOver) {
      child = _Result(
        item: item,
        height: dialHeight * 2.4,
        onOpenSets: onOpenSets,
        onMore: () {
          final store = ref.read(activeWorkoutProvider.notifier);
          item.skipped ? store.skip(w.at, skipped: false) : store.addSet(w.at);
        },
      );
    } else if (brief) {
      child = _Brief(
        exercise: item.exercise,
        set: item.sets[item.next!],
        height: dialHeight,
      );
    } else {
      child = _Dials(
        item: item,
        set: item.sets[item.next!],
        height: dialHeight,
        hold: w.clock == null ? null : hold,
      );
    }
    return SmoothSize(alignment: Alignment.bottomCenter, child: child);
  }
}

class _Dials extends ConsumerWidget {
  const _Dials({
    required this.item,
    required this.set,
    required this.height,
    required this.hold,
  });

  final WorkoutItem item;
  final WorkoutSet set;
  final double height;
  final Countdown? hold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.read(activeWorkoutProvider.notifier);
    final e = item.exercise;
    // The only number on screen can be even bigger.
    final alone = !e.isLoaded;
    final tall = alone ? height * 1.5 : height;
    return Column(
      children: [
        if (e.isLoaded)
          Dial(
            value: set.kg,
            format: Fmt.plain,
            unit: 'kg',
            label: 'Weight',
            widest: set.kg < 100 ? '88' : '188',
            widestPart: '.5',
            height: height,
            less: set.kg > e.minKg ? e.nextKg(set.kg, -1) : null,
            more: set.kg < e.maxKg ? e.nextKg(set.kg, 1) : null,
            onStep: store.stepKg,
          ),
        if (e.timed)
          _Seconds(item: item, set: set, height: tall, hold: hold)
        else
          Dial(
            value: set.reps,
            format: (v) => '$v',
            unit: set.reps == 1 ? 'rep' : 'reps',
            label: 'Reps',
            widest: set.reps < 10 ? '8' : '88',
            height: tall,
            stacked: alone,
            less: set.reps > e.minReps ? set.reps - 1 : null,
            more: set.reps < e.maxReps ? set.reps + 1 : null,
            onStep: store.stepReps,
          ),
        if (e.isBarbell)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 14),
            child: LoadedBar(load: loadBar(set.kg), height: height * 1.05),
          )
        else
          const V(10),
      ],
    );
  }
}

/// The next set in one line, and its bar.
class _Brief extends StatelessWidget {
  const _Brief({
    required this.exercise,
    required this.set,
    required this.height,
  });

  final Exercise exercise;
  final WorkoutSet set;
  final double height;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          exercise.setWords(set.kg, set.reps),
          style: KType.title.size(24).tint(context.k.onFloor),
        ),
        if (exercise.isBarbell) ...[
          const V(8),
          LoadedBar(load: loadBar(set.kg), height: height),
        ],
      ],
    ),
  );
}

/// The time to hold. While the clock runs it counts down: first the seconds to
/// get into position, then the time that is left.
class _Seconds extends ConsumerWidget {
  const _Seconds({
    required this.item,
    required this.set,
    required this.height,
    required this.hold,
  });

  final WorkoutItem item;
  final WorkoutSet set;
  final double height;
  final Countdown? hold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.read(activeWorkoutProvider.notifier);
    final e = item.exercise;
    final goal = set.reps;
    Widget dial(int seconds, {bool running = false, bool waiting = false}) {
      // Short times are seconds. Long ones are minutes, with the seconds small
      // beside them.
      final long = goal >= 100 && !waiting;
      return Dial(
        value: seconds,
        format: (s) =>
            long ? Fmt.clockTime(Duration(seconds: s.round())) : '$s',
        unit: long ? 'min' : 'sec',
        label: 'Time',
        widest: '88',
        widestPart: long ? ':88' : null,
        height: height,
        stacked: true,
        locked: running || waiting,
        quiet: waiting,
        less: goal > e.minReps ? e.nextReps(goal, -1) : null,
        more: goal < e.maxReps ? e.nextReps(goal, 1) : null,
        onStep: store.stepReps,
      );
    }

    final clock = hold;
    if (clock == null) return dial(goal);
    return ValueListenableBuilder(
      valueListenable: clock.seconds,
      builder: (context, left, _) => left > goal
          ? dial(left - goal, waiting: true)
          : dial(left, running: true),
    );
  }
}

/// What was done of an exercise that is over, one line for every weight.
class _Result extends StatelessWidget {
  const _Result({
    required this.item,
    required this.height,
    required this.onOpenSets,
    required this.onMore,
  });

  final WorkoutItem item;

  /// The most room the lines may take. They scroll when there are more.
  final double height;
  final VoidCallback onOpenSets;
  final VoidCallback onMore;

  List<String> get _lines {
    final e = item.exercise;
    final byWeight = <double, List<int>>{};
    for (final s in item.sets) {
      if (s.isDone) (byWeight[s.kg] ??= []).add(s.reps);
    }
    return [
      for (final MapEntry(key: kg, value: reps) in byWeight.entries)
        e.setsWords(kg, reps),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: height),
            child: SingleChildScrollView(
              child: Column(
                children: [
                  for (final (i, line) in _lines.indexed)
                    Reveal(
                      index: i,
                      child: Pressable(
                        onTap: onOpenSets,
                        scale: .98,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              const PlateMark(icon: Ph.check, size: 34),
                              const H(Gap.md),
                              Expanded(
                                child: Text(
                                  line,
                                  style: KType.heading.size(18).tint(k.onFloor),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const V(Gap.sm),
          FloorButton(
            item.skipped ? 'Do it after all' : 'One more set',
            onTap: onMore,
          ),
        ],
      ),
    );
  }
}
