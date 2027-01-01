import 'dart:math' as math;

import '../../../core/core.dart';
import '../../../data/data.dart';

/// A sensible target for [e]: what this member did last time, or a careful
/// start. Takes sets, reps and rest over from [like] when swapping one out.
PlannedExercise plannedLike(
  GymState gym,
  String memberId,
  Exercise e, {
  PlannedExercise? like,
}) {
  final last = gym.lastSets(memberId, e.id);
  final alike = like != null && exerciseById(like.exerciseId).timed == e.timed;
  return PlannedExercise(
    exerciseId: e.id,
    sets: like?.sets ?? (last.isEmpty ? (e.isEndurance ? 1 : 3) : last.length),
    reps: alike
        ? like.reps
        : last.firstOrNull?.reps ??
              (e.isEndurance
                  ? 300
                  : e.timed
                  ? 30
                  : 10),
    kg: last.isEmpty ? e.firstKg : last.map((s) => s.kg).reduce(math.max),
    rest: like?.rest ?? 90,
  );
}

/// How an exercise is counted and loaded.
extension Counting on Exercise {
  /// Long and steady: one stretch instead of sets.
  bool get isEndurance => zone == Zone.cardio;

  /// Smallest step of weight. Plates go on in pairs of 1.25.
  double get kgStep => switch (kit) {
    Kit.dumbbell || Kit.kettlebell => 1,
    _ => 2.5,
  };

  double get minKg => kit == Kit.barbell ? 10 : kgStep;
  double get maxKg => switch (kit) {
    Kit.barbell => 320,
    Kit.dumbbell => 60,
    Kit.kettlebell => 48,
    _ => 300,
  };

  /// Where to start when there is nothing to go by.
  double get firstKg => switch (kit) {
    Kit.barbell => 20,
    Kit.dumbbell || Kit.kettlebell => 8,
    Kit.machine || Kit.cable => 20,
    _ => 0,
  };

  int get minReps => timed ? 5 : 1;
  int get maxReps => timed ? 3540 : 99;

  /// One step heavier or lighter, landing on a weight that can be loaded.
  double nextKg(double kg, int by) {
    final steps = kg / kgStep;
    final to = by > 0 ? (steps + .01).floor() + by : (steps - .01).ceil() + by;
    return (to * kgStep).clamp(minKg, maxKg).toDouble();
  }

  /// One rep more or less, or a stretch of seconds: longer for longer times.
  int nextReps(int reps, int by) {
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
    return to.clamp(minReps, maxReps);
  }

  /// "72.5 kg for 6", "12 reps", "45 sec", without the exercise's name.
  String setWords(double kg, int reps) => timed
      ? secondsText(reps)
      : isLoaded
      ? '${Fmt.kg(kg)} for $reps'
      : Fmt.count(reps, 'rep');

  /// Several sets of one weight: "72.5 kg for 6, 6, 5", "12, 10 reps",
  /// "45, 40 sec".
  String setsWords(double kg, List<int> reps) => reps.length == 1
      ? setWords(kg, reps.single)
      : timed
      ? reps.every((r) => r < 120)
            ? '${reps.join(', ')} sec'
            : reps.map(secondsText).join(', ')
      : isLoaded
      ? '${Fmt.kg(kg)} for ${reps.join(', ')}'
      : '${reps.join(', ')} reps';
}

/// 45 sec, 5 min, 2:30 min.
String secondsText(int s) => s < 120
    ? '$s sec'
    : s % 60 == 0
    ? '${s ~/ 60} min'
    : '${Fmt.clockTime(Duration(seconds: s))} min';
