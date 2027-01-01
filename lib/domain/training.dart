import 'dart:math' as math;

import 'json.dart';
import 'muscle.dart';
import 'people.dart';
import 'zone.dart';

enum Kit {
  barbell('Barbell'),
  dumbbell('Dumbbells'),
  kettlebell('Kettlebell'),
  machine('Machine'),
  cable('Cable'),
  bodyweight('Bodyweight'),
  cardio('Cardio');

  const Kit(this.label);

  final String label;
}

/// An entry in the exercise library. The library ships with the app.
class const Exercise({
  required final String id,
  required final String name,

  /// Clip the athlete performs. See `motionClips`.
  required final String motion,
  required final Kit kit,
  required final Zone zone,
  required final List<Muscle> primary,
  final List<Muscle> secondary = const [],
  final Level level = Level.beginner,

  /// How to do it, in order.
  required final List<String> steps,

  /// What goes wrong, and the fix.
  final List<String> mistakes = const [],

  /// Counted in seconds instead of reps.
  final bool timed = false,
}) {
  /// Uses plates on a bar, so the plate calculator applies.
  bool get isBarbell => kit == Kit.barbell;
  bool get isLoaded => kit != Kit.bodyweight && kit != Kit.cardio;
}

/// An exercise with its targets inside a programme.
class const PlannedExercise({
  required final String exerciseId,
  final int sets = 3,

  /// Reps, or seconds for timed exercises.
  final int reps = 10,
  final double kg = 0,
  final int rest = 90,
  final String note = '',
}) {
  new fromJson(Json j)
    : this(
        exerciseId: j['exerciseId'] as String,
        sets: j['sets'] as int? ?? 3,
        reps: j['reps'] as int? ?? 10,
        kg: (j['kg'] as num? ?? 0).toDouble(),
        rest: j['rest'] as int? ?? 90,
        note: j['note'] as String? ?? '',
      );

  Json toJson() => {
    'exerciseId': exerciseId,
    'sets': sets,
    'reps': reps,
    'kg': kg,
    'rest': rest,
    'note': note,
  };

  PlannedExercise copyWith({
    String? exerciseId,
    int? sets,
    int? reps,
    double? kg,
    int? rest,
    String? note,
  }) => PlannedExercise(
    exerciseId: exerciseId ?? this.exerciseId,
    sets: sets ?? this.sets,
    reps: reps ?? this.reps,
    kg: kg ?? this.kg,
    rest: rest ?? this.rest,
    note: note ?? this.note,
  );
}

class const ProgramDay({
  required final String name,
  final List<PlannedExercise> items = const [],
}) {
  new fromJson(Json j)
    : this(
        name: j['name'] as String,
        items: listIn(j['items'], PlannedExercise.fromJson),
      );

  /// Rough length: 40 seconds a set plus rest, and time to set up.
  int get minutes {
    final seconds = items.fold(0, (s, e) => s + e.sets * (40 + e.rest) + 60);
    return math.max(10, (seconds / 60 / 5).round() * 5);
  }

  int get sets => items.fold(0, (s, e) => s + e.sets);

  Json toJson() => {
    'name': name,
    'items': [for (final i in items) i.toJson()],
  };

  ProgramDay copyWith({String? name, List<PlannedExercise>? items}) =>
      ProgramDay(name: name ?? this.name, items: items ?? this.items);
}

/// A training programme: a few days that repeat for some weeks.
class const Program({
  required final String id,
  required final String name,
  final String blurb = '',
  required final String authorId,
  final Goal goal = Goal.stronger,
  final Level level = Level.beginner,
  final int weeks = 6,
  final List<ProgramDay> days = const [],

  /// Written for one client, so it is not offered to everyone.
  final String? forMember,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        name: j['name'] as String,
        blurb: j['blurb'] as String? ?? '',
        authorId: j['authorId'] as String,
        goal: enumIn(Goal.values, j['goal'], Goal.stronger),
        level: enumIn(Level.values, j['level'], Level.beginner),
        weeks: j['weeks'] as int? ?? 6,
        days: listIn(j['days'], ProgramDay.fromJson),
        forMember: j['forMember'] as String?,
      );

  Json toJson() => {
    'id': id,
    'name': name,
    'blurb': blurb,
    'authorId': authorId,
    'goal': goal.name,
    'level': level.name,
    'weeks': weeks,
    'days': [for (final d in days) d.toJson()],
    'forMember': ?forMember,
  };

  Program copyWith({
    String? id,
    String? name,
    String? blurb,
    String? authorId,
    Goal? goal,
    Level? level,
    int? weeks,
    List<ProgramDay>? days,
    String? forMember,
  }) => Program(
    id: id ?? this.id,
    name: name ?? this.name,
    blurb: blurb ?? this.blurb,
    authorId: authorId ?? this.authorId,
    goal: goal ?? this.goal,
    level: level ?? this.level,
    weeks: weeks ?? this.weeks,
    days: days ?? this.days,
    forMember: forMember ?? this.forMember,
  );
}

/// The programme a member is following. Keyed by the member.
class const Assignment({
  required final String memberId,
  required final String programId,

  /// Who assigned it. The member's own id when they picked it themselves.
  required final String by,
  required final DateTime start,

  /// Workouts finished since [start].
  final int done = 0,
}) {
  new fromJson(Json j)
    : this(
        memberId: j['memberId'] as String,
        programId: j['programId'] as String,
        by: j['by'] as String,
        start: dateIn(j['start']),
        done: j['done'] as int? ?? 0,
      );

  Json toJson() => {
    'memberId': memberId,
    'programId': programId,
    'by': by,
    'start': dateOut(start),
    'done': done,
  };

  Assignment get next => Assignment(
    memberId: memberId,
    programId: programId,
    by: by,
    start: start,
    done: done + 1,
  );
}

/// One finished set.
class const LoggedSet({
  required final String exerciseId,
  final double kg = 0,

  /// Reps, or seconds for timed exercises.
  final int reps = 0,

  /// Beat the member's best at the time.
  final bool record = false,
}) {
  new fromJson(Json j)
    : this(
        exerciseId: j['e'] as String,
        kg: (j['k'] as num? ?? 0).toDouble(),
        reps: j['r'] as int? ?? 0,
        record: j['p'] as bool? ?? false,
      );

  double get volume => kg * reps;

  /// Estimated one-rep max (Epley).
  double get oneRepMax => reps <= 1 ? kg : kg * (1 + reps / 30);

  Json toJson() => {'e': exerciseId, 'k': kg, 'r': reps, if (record) 'p': true};
}

class const WorkoutLog({
  required final String id,
  required final String memberId,
  required final String name,
  required final DateTime start,
  required final int minutes,
  final List<LoggedSet> sets = const [],

  /// How it felt, 1 rough to 5 great. 0 when nobody said.
  final int feel = 3,
  final String note = '',
  final String? programId,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        name: j['name'] as String,
        start: dateIn(j['start']),
        minutes: j['minutes'] as int,
        sets: listIn(j['sets'], LoggedSet.fromJson),
        feel: j['feel'] as int? ?? 3,
        note: j['note'] as String? ?? '',
        programId: j['programId'] as String?,
      );

  double get volume => sets.fold(0, (s, e) => s + e.volume);
  int get records => sets.where((s) => s.record).length;

  /// Exercise ids in the order they were done.
  List<String> get exerciseIds => {for (final s in sets) s.exerciseId}.toList();

  Json toJson() => {
    'id': id,
    'memberId': memberId,
    'name': name,
    'start': dateOut(start),
    'minutes': minutes,
    'sets': [for (final s in sets) s.toJson()],
    'feel': feel,
    'note': note,
    'programId': ?programId,
  };
}

/// One line in a member's body log.
class const BodyEntry({
  required final String id,
  required final String memberId,
  required final DateTime on,
  required final double kg,
  final double? fat,
  final double? waist,
  final double? chest,
  final double? arm,
  final double? thigh,
}) {
  new fromJson(Json j)
    : this(
        id: j['id'] as String,
        memberId: j['memberId'] as String,
        on: dateIn(j['on']),
        kg: (j['kg'] as num).toDouble(),
        fat: (j['fat'] as num?)?.toDouble(),
        waist: (j['waist'] as num?)?.toDouble(),
        chest: (j['chest'] as num?)?.toDouble(),
        arm: (j['arm'] as num?)?.toDouble(),
        thigh: (j['thigh'] as num?)?.toDouble(),
      );

  Json toJson() => {
    'id': id,
    'memberId': memberId,
    'on': dateOut(on),
    'kg': kg,
    'fat': ?fat,
    'waist': ?waist,
    'chest': ?chest,
    'arm': ?arm,
    'thigh': ?thigh,
  };
}
