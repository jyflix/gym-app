import 'dart:math' as math;

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Hard sets a week that fill a muscle up. The same as on the member's own
/// muscle map.
const _enoughSets = 12;

/// Sets for every muscle in these exercises. Muscles that only help count half.
Map<Muscle, double> setsPerMuscle(Iterable<PlannedExercise> items) {
  final sets = <Muscle, double>{};
  for (final item in items) {
    final e = exerciseById(item.exerciseId);
    for (final m in e.primary) {
      sets[m] = (sets[m] ?? 0) + item.sets;
    }
    for (final m in e.secondary) {
      sets[m] = (sets[m] ?? 0) + item.sets * .5;
    }
  }
  return sets;
}

/// How much a week of these exercises trains every muscle, 0 to 1.
Map<Muscle, double> heatOf(Iterable<PlannedExercise> items) => {
  for (final MapEntry(:key, :value) in setsPerMuscle(items).entries)
    key: math.min(1, value / _enoughSets),
};

/// Muscles that a week of these exercises does not touch, big ones first.
List<Muscle> gapsIn(Iterable<PlannedExercise> items) {
  final sets = setsPerMuscle(items);
  return [
    for (final m in _byWeight)
      if ((sets[m] ?? 0) == 0) m,
  ];
}

/// Muscles in the order you would miss them.
const _byWeight = [
  Muscle.quads,
  Muscle.glutes,
  Muscle.lats,
  Muscle.chest,
  Muscle.hamstrings,
  Muscle.shoulders,
  Muscle.abs,
  Muscle.lowerBack,
  Muscle.triceps,
  Muscle.biceps,
  Muscle.calves,
  Muscle.traps,
  Muscle.obliques,
  Muscle.forearms,
];

/// Length of a day, or zero when nothing is planned.
int minutesOf(ProgramDay day) => day.items.isEmpty ? 0 : day.minutes;

/// "4 × 6 at 72.5 kg", "3 × 10", "3 × 45 sec", "5 min".
String targetWords(PlannedExercise p) {
  final e = exerciseById(p.exerciseId);
  final count = e.timed ? secondsWords(p.reps) : '${p.reps}';
  final times = p.sets == 1 && e.timed ? count : '${p.sets} × $count';
  return e.isLoaded && p.kg > 0 ? '$times at ${Fmt.kg(p.kg)}' : times;
}

/// "45 sec", "5 min", "2:30 min".
String secondsWords(int s) => s < 120
    ? '$s sec'
    : s % 60 == 0
    ? '${s ~/ 60} min'
    : '${Fmt.clockTime(Duration(seconds: s))} min';

/// "Get stronger, intermediate, 8 weeks".
String factsOf(Goal goal, Level level, int weeks) =>
    // The number stays on the same line as its word.
    '${goal.label}, ${level.short.toLowerCase()}, ${Fmt.count(weeks, 'week').replaceAll(' ', '\u00a0')}';

/// How an exercise is counted and loaded.
extension Loading on Exercise {
  /// Long and steady: one stretch instead of sets.
  bool get isEndurance => zone == Zone.cardio;

  /// Smallest step of weight. Plates go on in pairs of 1.25.
  double get kgStep => switch (kit) {
    Kit.dumbbell || Kit.kettlebell => 1,
    _ => 2.5,
  };

  double get leastKg => kit == Kit.barbell ? 10 : kgStep;
  double get mostKg => switch (kit) {
    Kit.barbell => 320,
    Kit.dumbbell => 60,
    Kit.kettlebell => 48,
    _ => 300,
  };

  /// Where to start when there is nothing to go by.
  double get firstKg => switch (kit) {
    Kit.barbell || Kit.machine || Kit.cable => 20,
    Kit.dumbbell || Kit.kettlebell => 8,
    _ => 0,
  };

  /// One step heavier or lighter, on a weight that can be loaded. Zero, below
  /// the lightest one, leaves the weight to whoever trains. Null where it ends.
  double? nextKg(double kg, int by) {
    if (by < 0 && kg <= leastKg) return kg == 0 ? null : 0;
    final steps = kg / kgStep;
    final to = by > 0 ? (steps + .01).floor() + by : (steps - .01).ceil() + by;
    final next = (to * kgStep).clamp(leastKg, mostKg).toDouble();
    return next == kg ? null : next;
  }

  /// One rep more or less, or a stretch of seconds: longer for longer times.
  int? nextReps(int reps, int by) {
    final from = by < 0 ? reps - 1 : reps;
    final step = !timed
        ? 1
        : from < 120
        ? 5
        : from < 600
        ? 30
        : 60;
    final to = by > 0
        ? (reps ~/ step + by) * step
        : ((reps + step - 1) ~/ step + by) * step;
    final next = to.clamp(timed ? 5 : 1, timed ? 3600 : 50);
    return next == reps ? null : next;
  }
}

/// One step more or less rest in seconds, or null where it ends.
int? nextRest(int seconds, int by) {
  const step = 15;
  final to = by > 0
      ? (seconds ~/ step + by) * step
      : ((seconds + step - 1) ~/ step + by) * step;
  final next = to.clamp(15, 600);
  return next == seconds ? null : next;
}

/// A sensible target for [e]: what this client did last time, or a careful
/// start.
PlannedExercise firstTarget(GymState gym, Exercise e, {String? memberId}) {
  final last = memberId == null
      ? const <LoggedSet>[]
      : gym.lastSets(memberId, e.id);
  return PlannedExercise(
    exerciseId: e.id,
    sets: last.isNotEmpty ? last.length.clamp(1, 12) : (e.isEndurance ? 1 : 3),
    reps:
        last.firstOrNull?.reps ??
        (e.isEndurance
            ? 300
            : e.timed
            ? 30
            : 10),
    kg: last.isEmpty ? e.firstKg : last.map((s) => s.kg).reduce(math.max),
    rest: e.isBarbell ? 120 : 75,
  );
}
