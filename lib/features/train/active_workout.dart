import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/core.dart';
import '../../data/boot.dart';
import '../../data/data.dart';
import 'play/counting.dart';
import 'play/workout_state.dart';

export 'play/counting.dart';
export 'play/workout_state.dart';

/// Every workout of their programme is done.
bool programIsOver(GymState g, String memberId) {
  final p = g.programOf(memberId);
  return p != null &&
      (g.assignments[memberId]?.done ?? 0) >= p.weeks * p.days.length;
}

/// Holds the workout of the person who is signed in, and keeps it on the device
/// until it is saved or thrown away. Leaving the player, locking the phone or
/// closing the app loses nothing.
class ActiveWorkoutStore extends Notifier<ActiveWorkout?> {
  /// Workouts by person, for when someone switches accounts half way.
  final Map<String, ActiveWorkout> _kept = {};
  int _round = 0;
  bool _loaded = false;
  Future<void> _ready = Future.value();

  /// Time to get into position before a timed set starts to count.
  static const lead = Duration(seconds: 4);

  /// Nobody trains on after standing around this long. Anything shorter may be a
  /// warm-up, or sets that are ticked off afterwards.
  static const _idle = Duration(minutes: 90);

  @override
  ActiveWorkout? build() {
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    final round = ref.watch(demoRoundProvider);
    if (round != _round) {
      // The club started over, and with it everything on the device.
      _round = round;
      _loaded = true;
      _kept.clear();
    }
    if (!_loaded) _ready = _load();
    return _kept[me];
  }

  /// Done once workouts from before the last start have been read.
  Future<void> get ready => _ready;

  Future<void> _load() async {
    final saved = await ref.read(bootProvider).vault.readAll(_key);
    // The club started over in the meantime.
    if (_loaded) return;
    _loaded = true;
    final gym = ref.read(gymProvider);
    for (final MapEntry(:key, :value) in saved.entries) {
      if (value.isEmpty) continue;
      final id = key.substring(_key.length);
      try {
        final w = ActiveWorkout.fromJson((jsonDecode(value) as Map).cast());
        // The club got it, and then the phone died.
        final done = gym.workoutsOf(id).any((log) => log.start == w.start);
        if (!done) _kept.putIfAbsent(id, () => w);
      } catch (_) {
        // Written by another version. Nothing else depends on it.
      }
    }
    if (ref.mounted && state == null) state = _kept[_me];
  }

  static const _key = 'workout.';
  String? get _me => ref.read(sessionProvider).personId;

  void _put(ActiveWorkout? next) {
    final me = _me;
    if (me == null) return;
    next == null ? _kept.remove(me) : _kept[me] = next;
    state = next;
    ref
        .read(bootProvider)
        .vault
        .write('$_key$me', next == null ? '' : jsonEncode(next.toJson()));
  }

  void _edit(ActiveWorkout Function(ActiveWorkout w) change) {
    final w = state;
    if (w != null) _put(change(w));
  }

  // Start and end -------------------------------------------------------------

  /// Starts a workout. There is only ever one, so a running one stays. Another
  /// one of a programme that is over starts it again from week one.
  void begin({
    required String name,
    required List<PlannedExercise> plan,
    String? programId,
  }) {
    if (state != null) return;
    if (programId != null && programIsOver(ref.read(gymProvider), _me ?? '')) {
      ref.read(gymProvider.notifier).restartProgram();
    }
    _put(
      ActiveWorkout(
        name: name,
        start: now(),
        programId: programId,
        items: [for (final p in plan) WorkoutItem.fromPlan(p)],
      ),
    );
  }

  /// Starts the day that is up next in the programme. Returns false without a
  /// programme.
  bool beginNext() {
    final me = _me;
    final next = me == null ? null : ref.read(gymProvider).nextWorkout(me);
    if (next == null) return false;
    begin(
      name: next.day.name,
      plan: next.day.items,
      programId: next.program.id,
    );
    return true;
  }

  /// Starts an empty workout, to add exercises to on the way.
  void beginFree() => begin(name: 'Free training', plan: const []);

  /// Stops the clock. When the last set is long ago, someone forgot to press
  /// finish, so the workout ends shortly after that set.
  void finish() => _edit((w) {
    final t = now();
    var last = w.lastSetAt;
    // Yesterday's sets, when the workout goes on today.
    if (last != null && last.isBefore(w.start)) last = w.start;
    final forgotten = last != null && t.difference(last).inMinutes > 40;
    return w.timing().change(
      end: forgotten ? last.add(const Duration(minutes: 2)) : t,
    );
  });

  /// Throws the workout away.
  void drop() => _put(null);

  /// Lets go of the workout after the club has got it. The copy on the device
  /// goes last: if the phone dies in between, the workout is there.
  Future<void> handedOver() async {
    final me = _me;
    if (me == null) return;
    _kept.remove(me);
    state = null;
    final vault = ref.read(bootProvider).vault;
    await ref.read(gymSaverProvider).flush();
    if (!_kept.containsKey(me)) await vault.write('$_key$me', '');
  }

  // The set in front of you ---------------------------------------------------

  /// Turns the weight of the set that is up one step up or down. The sets after
  /// it follow.
  void stepKg(int by) => _turn((e, s) => s.change(kg: e.nextKg(s.kg, by)));

  /// The same for its reps or seconds.
  void stepReps(int by) =>
      _turn((e, s) => s.change(reps: e.nextReps(s.reps, by)));

  void _turn(WorkoutSet Function(Exercise e, WorkoutSet s) turn) => _edit((w) {
    final item = w.item;
    final next = item?.next;
    if (item == null || next == null) return w;
    final set = turn(item.exercise, item.sets[next]);
    return w.withItem(
      w.at,
      item.withSets([
        for (final (i, s) in item.sets.indexed) i < next || s.isDone ? s : set,
      ]),
    );
  });

  /// The workout without the hours in which nothing happened before a set that
  /// is finished at [t]: it was opened early, or goes on the next day.
  ActiveWorkout _awake(
    ActiveWorkout w,
    Exercise e,
    WorkoutSet set,
    DateTime t,
  ) {
    final last = w.lastSetAt;
    final since = last != null && last.isAfter(w.start) ? last : w.start;
    final work = Duration(seconds: e.timed ? set.reps : 0);
    final idle = t.difference(since) - work;
    return idle < _idle
        ? w
        : w.startingAt(w.start.add(idle - const Duration(minutes: 5)));
  }

  /// Marks the set that is up as done and moves on. [reps] is what was really
  /// done, when that differs. Returns whether it beat the best so far.
  bool complete({int? reps}) {
    final w = state;
    final item = w?.item;
    final next = item?.next;
    if (w == null || item == null || next == null) return false;
    final t = now();
    final set = item.sets[next].change(reps: reps).finish(t);
    final best = toBeat(item.exerciseId);
    final done = _awake(w, item.exercise, set, t).withItem(
      w.at,
      item.withSets([
        for (final (i, s) in item.sets.indexed) i == next ? set : s,
      ]),
    );
    final pause = done.setsLeft > 0 && ref.read(prefsProvider).autoRest;
    _put(
      done
          .change(at: done.item!.isOver ? done.openAfter(w.at) : w.at)
          .timing(
            rest: pause
                ? RestBreak(
                    from: t,
                    until: t.add(Duration(seconds: item.rest)),
                  )
                : null,
          ),
    );
    return best != null &&
        beats(
          LoggedSet(exerciseId: item.exerciseId, kg: set.kg, reps: set.reps),
          best,
        );
  }

  /// The set to beat: the best ever, or the best of today. Null the first time,
  /// because that sets the mark.
  LoggedSet? toBeat(String exerciseId) {
    final me = _me;
    if (me == null) return null;
    var best = ref.read(gymProvider).recordsOf(me)[exerciseId]?.set;
    for (final s in state?.log ?? const <LoggedSet>[]) {
      if (s.exerciseId != exerciseId) continue;
      if (best == null || beats(s, best)) best = s;
    }
    return best;
  }

  void goTo(int index) => _edit(
    (w) => index == w.at || index < 0 || index >= w.items.length
        ? w
        : w.timing(rest: w.rest).change(at: index),
  );

  // Time ----------------------------------------------------------------------

  /// Starts a break by hand, as long as the last exercise asks for.
  void startRest() => _edit((w) {
    final t = now();
    final seconds = w.item?.rest ?? 90;
    return w.timing(
      rest: RestBreak(
        from: t,
        until: t.add(Duration(seconds: seconds)),
      ),
    );
  });

  void moreRest(int seconds) => _edit((w) {
    final rest = w.rest;
    if (rest == null) return w;
    return w.timing(
      rest: RestBreak(
        from: rest.from,
        until: rest.until.add(Duration(seconds: seconds)),
      ),
    );
  });

  void endRest() => _edit((w) => w.rest == null ? w : w.timing());

  void startClock() => _edit((w) => w.timing(clock: now().add(lead)));

  void stopClock() => _edit((w) => w.clock == null ? w : w.timing());

  /// The phone's clock was put back, so a break or a timed set seems to have
  /// more left than it ever had. It starts over.
  void mendTime() => _edit((w) {
    final t = now();
    return w.timing(
      rest: switch (w.rest) {
        final r? when r.until.difference(t) > r.length => RestBreak(
          from: t,
          until: t.add(r.length),
        ),
        final r => r,
      },
      clock: switch (w.clock) {
        final c? when c.difference(t) > lead => t.add(lead),
        final c => c,
      },
    );
  });

  // The whole list ------------------------------------------------------------

  void editSet(int item, int set, {double? kg, int? reps}) => _edit((w) {
    final x = w.items[item];
    final next = w.withItem(
      item,
      x.withSets([
        for (final (i, s) in x.sets.indexed)
          i == set ? s.change(kg: kg, reps: reps) : s,
      ]),
    );
    return reps != null && w.isCounting(item, set)
        ? next.timing(rest: w.rest)
        : next;
  });

  /// Ticks a set off by hand, or takes the tick back.
  void tickSet(int item, int set) => _edit((w) {
    final x = w.items[item];
    final t = now();
    final old = x.sets[set];
    final ticked = old.isDone ? old.reopened : old.finish(t);
    final from = ticked.isDone ? _awake(w, x.exercise, ticked, t) : w;
    final next = from.withItem(
      item,
      x.withSets([for (final (i, s) in x.sets.indexed) i == set ? ticked : s]),
    );
    // Taking back an earlier tick puts another set up as well.
    final moved = item == w.at && next.item?.next != x.next;
    return _onward(moved ? next.timing(rest: w.rest) : next);
  });

  /// Adds a set like the last one.
  void addSet(int item) => _edit((w) {
    final x = w.items[item];
    final like = x.sets.lastOrNull ?? const WorkoutSet();
    final next = w.withItem(
      item,
      x.withSets([...x.sets, like.reopened]).withSkipped(false),
    );
    return w.item?.isOver ?? true ? next.change(at: item) : next;
  });

  /// Takes a set out. The last one stays: skip the exercise instead.
  void removeSet(int item, int set) => _edit((w) {
    final x = w.items[item];
    if (x.sets.length < 2) return w;
    final from = w.isCounting(item, set) ? w.timing(rest: w.rest) : w;
    return _onward(
      from.withItem(
        item,
        x.withSets([
          for (final (i, s) in x.sets.indexed)
            if (i != set) s,
        ]),
      ),
    );
  });

  void skip(int item, {bool skipped = true}) => _edit((w) {
    final next = w.withItem(item, w.items[item].withSkipped(skipped));
    return skipped
        ? _onward(next)
        : next.timing(rest: next.rest).change(at: item);
  });

  /// Adds an exercise at the end, with what was done last time.
  void addExercise(Exercise e) => _edit((w) {
    final me = _me;
    if (me == null) return w;
    final plan = plannedLike(ref.read(gymProvider), me, e);
    final items = [...w.items, WorkoutItem.fromPlan(plan)];
    return w.change(
      items: items,
      at: w.item?.isOver ?? true ? items.length - 1 : w.at,
    );
  });

  /// Keeps an exercise on screen that still has something to do. Nobody has to
  /// rest when nothing is left.
  ActiveWorkout _onward(ActiveWorkout w) => w.setsLeft == 0
      ? w.timing()
      : w.item?.isOver ?? false
      ? w.timing(rest: w.rest).change(at: w.openAfter(w.at))
      : w;
}

final activeWorkoutProvider =
    NotifierProvider<ActiveWorkoutStore, ActiveWorkout?>(
      ActiveWorkoutStore.new,
    );
