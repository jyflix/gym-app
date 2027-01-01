import 'dart:math' as math;

import '../../core/core.dart';
import '../../data/data.dart';
import 'words.dart';

/// Less weight and more reps, or the other way round: only the estimated max
/// tells which of two sets was better.
bool maxDecides(LoggedSet a, LoggedSet b) =>
    (b.kg - a.kg) * (b.oneRepMax - a.oneRepMax) < 0;

/// A lift over the whole time someone has done it.
class const Lift({
  required final Exercise exercise,

  /// The best set ever, and when it happened.
  required final LoggedSet best,
  required final DateTime at,

  /// The best set of the first workout that had it.
  required final LoggedSet first,
  required final DateTime firstAt,
}) {
  /// Nothing has been added to it yet.
  bool get isNew => !beats(best, first);

  /// The best set had less weight than the first one, and more reps.
  bool get _byMax => maxDecides(first, best);

  /// Kilos, reps or seconds added since the first time.
  double get gain => _byMax
      ? best.oneRepMax - first.oneRepMax
      : best.kg > 0 && best.kg != first.kg
      ? best.kg - first.kg
      : (best.reps - first.reps).toDouble();

  /// "17.5 kg up", "Your max is 12.5 kg up".
  String get rise =>
      _byMax ? 'Your max is ${Fmt.kg(gain)} up' : '${gainText.substring(1)} up';

  /// "+17.5 kg", "+12.5 kg max", "+3 reps", "+15 seconds".
  String get gainText => _byMax
      ? '+${Fmt.kg(gain)} max'
      : best.kg > 0 && best.kg != first.kg
      ? '+${Fmt.kg(gain)}'
      : exercise.timed
      ? '+${gain.round()} seconds'
      : '+${Fmt.count(gain.round(), 'rep')}';

  /// What the first time was like, in the same unit as [gainText].
  String get startText => _byMax
      ? '${Fmt.kg(first.oneRepMax)} max'
      : best.kg > 0 && best.kg != first.kg
      ? Fmt.kg(first.kg)
      : exercise.timed
      ? '${first.reps} seconds'
      : Fmt.count(first.reps, 'rep');

  /// What sorts lifts from heavy to light.
  double get weight => best.oneRepMax;
}

/// Questions about progress that only these screens ask.
extension ProgressQueries on GymState {
  /// Every lift someone has done, most recent best first.
  List<Lift> liftsOf(String memberId) {
    final best = recordsOf(memberId);
    final first = <String, (LoggedSet, DateTime)>{};
    for (final w in workoutsOf(memberId).reversed) {
      for (final s in w.sets) {
        final f = first[s.exerciseId];
        if (f == null || (f.$2 == w.start && beats(s, f.$1))) {
          first[s.exerciseId] = (s, w.start);
        }
      }
    }
    return [
      for (final MapEntry(key: id, value: r) in best.entries)
        Lift(
          exercise: exerciseById(id),
          best: r.set,
          at: r.at,
          first: first[id]?.$1 ?? r.set,
          firstAt: first[id]?.$2 ?? r.at,
        ),
    ]..sort((a, b) => b.at.compareTo(a.at));
  }

  /// Every time a lift got better, oldest first. Starts with the first time.
  List<Record> milestonesOf(String memberId, String exerciseId) {
    final out = <Record>[];
    for (final w in workoutsOf(memberId).reversed) {
      LoggedSet? top;
      for (final s in w.sets) {
        if (s.exerciseId == exerciseId && (top == null || beats(s, top))) {
          top = s;
        }
      }
      if (top != null && (out.isEmpty || beats(top, out.last.set))) {
        out.add((set: top, at: w.start));
      }
    }
    return out;
  }

  /// The best set of every workout that had a lift, oldest first: estimated
  /// max for weights, reps or seconds otherwise.
  List<(DateTime, double)> trendOf(String memberId, String exerciseId) => [
    for (final w in workoutsOf(memberId).reversed)
      if ([
            for (final s in w.sets)
              if (s.exerciseId == exerciseId)
                s.kg > 0 ? s.oneRepMax : s.reps.toDouble(),
          ]
          case final all when all.isNotEmpty)
        (w.start, all.reduce(math.max)),
  ];

  /// How much better the best lifts of the last [days] days are than those of
  /// the [days] before, on average. Null when there is nothing to compare.
  double? strengthChange(String memberId, {int days = 30}) {
    final t = now();
    final turn = t.subtract(Duration(days: days));
    final start = turn.subtract(Duration(days: days));
    final late = <String, double>{};
    final early = <String, double>{};
    for (final w in workoutsOf(memberId)) {
      if (w.start.isBefore(start)) break;
      final side = w.start.isBefore(turn) ? early : late;
      for (final s in w.sets) {
        final v = s.kg > 0 ? s.oneRepMax : s.reps.toDouble();
        side.update(s.exerciseId, (b) => math.max(b, v), ifAbsent: () => v);
      }
    }
    final ratios = [
      for (final e in late.entries)
        if (early[e.key] case final before? when before > 0)
          e.value / before - 1,
    ];
    if (ratios.isEmpty) return null;
    return ratios.reduce((a, b) => a + b) / ratios.length;
  }

  /// Minutes trained per day: the workout, or the visit when none was logged.
  Map<DateTime, double> activeDays(String memberId) {
    final out = <DateTime, double>{};
    for (final w in workoutsOf(memberId)) {
      final day = dayOf(w.start);
      out[day] = (out[day] ?? 0) + w.minutes;
    }
    for (final v in visitsOf(memberId)) {
      out.putIfAbsent(
        dayOf(v.inAt),
        () => math
            .max(1, (v.outAt ?? now()).difference(v.inAt).inMinutes)
            .toDouble(),
      );
    }
    return out;
  }
}

/// How body weight moved and what is left to the goal, in one or two short
/// sentences.
String weightStory(List<BodyEntry> log, double goal) {
  if (log.isEmpty) return 'Log your weight to see where it goes.';
  final now = log.last.kg;
  final change = now - log.first.kg;
  final since = backThen(log.first.on);
  final moved = change.abs() < .25
      ? 'Steady since $since.'
      : '${Fmt.kg(change.abs())} ${change < 0 ? 'down' : 'up'} since $since.';
  final left = now - goal;
  final togo = left.abs() < .5
      ? 'You are at your goal.'
      : whole('${Fmt.kg(left.abs())} to go.');
  return log.length == 1 ? togo : '$moved $togo';
}
