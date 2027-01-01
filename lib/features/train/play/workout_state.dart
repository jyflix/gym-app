import 'dart:math' as math;

import '../../../data/data.dart';
import '../../../domain/json.dart';

/// One set of the running workout. It counts once it has a time.
class const WorkoutSet({
  final double kg = 0,

  /// Reps, or seconds for timed exercises.
  final int reps = 10,
  final DateTime? doneAt,
}) {
  new fromJson(Json j)
    : this(
        kg: (j['k'] as num? ?? 0).toDouble(),
        reps: j['r'] as int? ?? 0,
        doneAt: dateInOrNull(j['d']),
      );

  bool get isDone => doneAt != null;

  WorkoutSet change({double? kg, int? reps}) =>
      WorkoutSet(kg: kg ?? this.kg, reps: reps ?? this.reps, doneAt: doneAt);

  WorkoutSet finish(DateTime at) => WorkoutSet(kg: kg, reps: reps, doneAt: at);

  WorkoutSet get reopened => WorkoutSet(kg: kg, reps: reps);

  Json toJson() => {
    'k': kg,
    'r': reps,
    if (doneAt case final at?) 'd': dateOut(at),
  };
}

/// An exercise of the running workout with all its sets.
class const WorkoutItem({
  required final String exerciseId,
  final List<WorkoutSet> sets = const [],

  /// Seconds of rest after each set.
  final int rest = 90,

  /// A word from whoever wrote the programme.
  final String note = '',
  final bool skipped = false,
}) {
  new fromPlan(PlannedExercise p)
    : this(
        exerciseId: p.exerciseId,
        rest: p.rest,
        note: p.note,
        sets: List.filled(
          math.max(1, p.sets),
          WorkoutSet(kg: p.kg, reps: p.reps),
        ),
      );

  new fromJson(Json j)
    : this(
        exerciseId: j['e'] as String,
        sets: listIn(j['s'], WorkoutSet.fromJson),
        rest: j['p'] as int? ?? 90,
        note: j['n'] as String? ?? '',
        skipped: j['x'] as bool? ?? false,
      );

  Exercise get exercise => exerciseById(exerciseId);

  int get setsDone => sets.where((s) => s.isDone).length;

  /// Index of the set that is up, or null when all are done.
  int? get next {
    final i = sets.indexWhere((s) => !s.isDone);
    return i < 0 ? null : i;
  }

  /// Nothing left to do here.
  bool get isOver => skipped || next == null;

  WorkoutItem withSets(List<WorkoutSet> sets) => WorkoutItem(
    exerciseId: exerciseId,
    sets: sets,
    rest: rest,
    note: note,
    skipped: skipped,
  );

  WorkoutItem withSkipped(bool skipped) => WorkoutItem(
    exerciseId: exerciseId,
    sets: sets,
    rest: rest,
    note: note,
    skipped: skipped,
  );

  Json toJson() => {
    'e': exerciseId,
    's': [for (final s in sets) s.toJson()],
    'p': rest,
    if (note.isNotEmpty) 'n': note,
    if (skipped) 'x': true,
  };
}

/// A break between two sets, as moments in time. It stays right when the phone
/// was locked meanwhile.
class const RestBreak({
  required final DateTime from,
  required final DateTime until,
}) {
  new fromJson(Json j)
    : this(from: dateIn(j['from']), until: dateIn(j['until']));

  Duration get length => until.difference(from);

  Json toJson() => {'from': dateOut(from), 'until': dateOut(until)};
}

/// The workout someone is in the middle of.
class const ActiveWorkout({
  required final String name,
  required final DateTime start,
  final List<WorkoutItem> items = const [],

  /// Set when finishing it moves the programme on.
  final String? programId,

  /// The exercise on screen.
  final int at = 0,
  final RestBreak? rest,

  /// When the running timed set starts to count. A few seconds ahead at first,
  /// to get into position.
  final DateTime? clock,

  /// When it was finished. From then on only the result is left to save.
  final DateTime? end,
}) {
  new fromJson(Json j)
    : this(
        name: j['name'] as String,
        start: dateIn(j['start']),
        items: listIn(j['items'], WorkoutItem.fromJson),
        programId: j['program'] as String?,
        at: j['at'] as int? ?? 0,
        rest: j['rest'] == null
            ? null
            : RestBreak.fromJson((j['rest'] as Map).cast()),
        end: dateInOrNull(j['end']),
      );

  /// The clock is running for this set.
  bool isCounting(int index, int set) =>
      clock != null && index == at && item?.next == set;

  /// The exercise on screen, or null in an empty workout.
  WorkoutItem? get item => items.elementAtOrNull(at);

  int get setsDone => items.fold(0, (n, i) => n + i.setsDone);

  /// Sets still to do. Skipped exercises don't count.
  int get setsLeft =>
      items.fold(0, (n, i) => n + (i.skipped ? 0 : i.sets.length - i.setsDone));

  /// Everything that was planned is done or skipped.
  bool get isComplete => setsDone > 0 && setsLeft == 0;

  DateTime? get lastSetAt {
    DateTime? last;
    for (final i in items) {
      for (final s in i.sets) {
        final at = s.doneAt;
        if (at != null && (last == null || at.isAfter(last))) last = at;
      }
    }
    return last;
  }

  /// The finished sets, ready to be saved.
  List<LoggedSet> get log => [
    for (final i in items)
      for (final s in i.sets)
        if (s.isDone)
          LoggedSet(exerciseId: i.exerciseId, kg: s.kg, reps: s.reps),
  ];

  /// How long it took so far, or in total.
  Duration elapsed(DateTime now) => (end ?? now).difference(start);

  ActiveWorkout change({List<WorkoutItem>? items, int? at, DateTime? end}) =>
      ActiveWorkout(
        name: name,
        start: start,
        items: items ?? this.items,
        programId: programId,
        at: at ?? this.at,
        rest: rest,
        clock: clock,
        end: end ?? this.end,
      );

  /// The same workout, as if it had begun at [start].
  ActiveWorkout startingAt(DateTime start) => ActiveWorkout(
    name: name,
    start: start,
    items: items,
    programId: programId,
    at: at,
    rest: rest,
    clock: clock,
    end: end,
  );

  /// The same workout with this break and this clock, or without. It goes on
  /// then, so an earlier finish no longer counts.
  ActiveWorkout timing({RestBreak? rest, DateTime? clock}) => ActiveWorkout(
    name: name,
    start: start,
    items: items,
    programId: programId,
    at: at,
    rest: rest,
    clock: clock,
  );

  ActiveWorkout withItem(int index, WorkoutItem item) => change(
    items: [for (final (i, x) in items.indexed) i == index ? item : x],
  );

  /// The next exercise with something left to do, looking ahead first.
  int? openAfter(int index) {
    for (var step = 1; step <= items.length; step++) {
      final i = (index + step) % items.length;
      if (!items[i].isOver) return i;
    }
    return null;
  }

  Json toJson() => {
    'name': name,
    'start': dateOut(start),
    'items': [for (final i in items) i.toJson()],
    'program': ?programId,
    'at': at,
    'rest': ?rest?.toJson(),
    if (end case final end?) 'end': dateOut(end),
  };
}
