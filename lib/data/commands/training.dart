import '../../core/format.dart';
import '../../domain/domain.dart';
import '../exercises.dart';
import '../foods.dart';
import '../gym_queries.dart';
import 'base.dart';

/// What a finished workout earned.
typedef WorkoutResult = ({
  WorkoutLog log,
  int xp,
  List<LoggedSet> records,
  List<Award> awards,
});

/// Workouts, programmes, body and food.
mixin TrainingCommands on GymCommands {
  /// Saves the signed-in member's workout, finds new records and moves their
  /// programme on.
  WorkoutResult finishWorkout({
    required String name,
    required DateTime start,
    required int minutes,
    required List<LoggedSet> sets,
    int feel = 3,
    String note = '',
    String? programId,
  }) {
    if (sets.isEmpty) {
      throw const GymRule('Finish at least one set first.');
    }
    final who = me;
    final before = {
      for (final e in state.recordsOf(who.id).entries) e.key: e.value.set,
    };
    final marked = <LoggedSet>[];
    final records = <String, LoggedSet>{};
    for (final s in sets) {
      final best = before[s.exerciseId];
      // The first time sets the mark, it does not beat it.
      final record = best != null && beats(s, best);
      final set = LoggedSet(
        exerciseId: s.exerciseId,
        kg: s.kg,
        reps: s.reps,
        record: record,
      );
      marked.add(set);
      if (best == null || record) before[s.exerciseId] = set;
      if (record) records[s.exerciseId] = set;
    }
    final log = WorkoutLog(
      id: newId('w'),
      memberId: who.id,
      name: name,
      start: start,
      minutes: minutes < 1 ? 1 : minutes,
      sets: marked,
      feel: feel,
      note: note.trim(),
      programId: programId,
    );
    final a = state.assignments[who.id];
    set(
      state.copyWith(
        workouts: [log, ...state.workouts],
        assignments: a != null && a.programId == programId
            ? {...state.assignments, who.id: a.next}
            : null,
      ),
    );
    final xp = 50 + sets.length * 2 + records.length * 25;
    addXp(who.id, xp);

    post(
      PostKind.workout,
      '$name, ${Fmt.minutes(log.minutes)}${log.volume > 0 ? ', ${Fmt.volume(log.volume)}' : ''}.',
    );
    for (final r in records.values.take(1)) {
      post(
        PostKind.record,
        '${exerciseById(r.exerciseId).name}, ${setText(r)}.',
      );
    }
    final trainer = state.profileOf(who.id).trainerId;
    if (trainer != null) {
      tell(
        trainer,
        '${who.firstName} finished $name',
        body: records.isEmpty
            ? '${Fmt.count(sets.length, 'set')}, ${Fmt.minutes(log.minutes)}'
            : '${Fmt.count(records.length, 'new record')}!',
        kind: records.isEmpty ? NoticeKind.training : NoticeKind.win,
        route: '/trainer/client/${who.id}',
      );
    }
    final awards = checkAwards(who.id, quiet: true);
    return (log: log, xp: xp, records: records.values.toList(), awards: awards);
  }

  /// The signed-in member picks a programme themselves.
  void followProgram(String programId) {
    final p = state.program(programId);
    if (p == null) throw const GymRule('That programme was removed.');
    _assign(me.id, p);
  }

  /// Starts the signed-in member's programme from week one. Whoever gave it to
  /// them stays named.
  void restartProgram() {
    final a = state.assignments[me.id];
    if (a == null) return;
    set(
      state.copyWith(
        assignments: {
          ...state.assignments,
          a.memberId: Assignment(
            memberId: a.memberId,
            programId: a.programId,
            by: a.by,
            start: now(),
          ),
        },
      ),
    );
  }

  void stopProgram() {
    final left = {...state.assignments}..remove(me.id);
    set(state.copyWith(assignments: left));
  }

  void assignProgram(String memberId, String programId) {
    need(Permission.writePrograms);
    final p = state.program(programId);
    if (p == null) throw const GymRule('That programme was removed.');
    _assign(memberId, p);
    tell(
      memberId,
      '${me.firstName} gave you a programme',
      body: '${p.name}, ${Fmt.count(p.days.length, 'day')} a week',
      kind: NoticeKind.training,
      route: '/member/train',
    );
    log(
      AuditKind.training,
      'Assigned ${p.name} to ${state.person(memberId).name}',
    );
  }

  void _assign(String memberId, Program p) => set(
    state.copyWith(
      assignments: {
        ...state.assignments,
        memberId: Assignment(
          memberId: memberId,
          programId: p.id,
          by: me.id,
          start: now(),
        ),
      },
    ),
  );

  /// Adds or updates a programme and returns its id. Pass an empty id for a new
  /// one.
  String saveProgram(Program p) {
    need(Permission.writePrograms);
    if (p.name.trim().isEmpty) {
      throw const GymRule('Give the programme a name.');
    }
    if (p.days.every((d) => d.items.isEmpty)) {
      throw const GymRule('Add at least one exercise.');
    }
    final exists = state.program(p.id) != null;
    final saved = exists ? p : p.copyWith(id: newId('prog'), authorId: me.id);
    set(
      state.copyWith(
        programs: exists
            ? [for (final x in state.programs) x.id == p.id ? saved : x]
            : [saved, ...state.programs],
      ),
    );
    log(
      AuditKind.training,
      '${exists ? 'Updated' : 'Wrote'} the programme ${saved.name}',
    );
    return saved.id;
  }

  void deleteProgram(String id) {
    need(Permission.writePrograms);
    final p = state.program(id);
    if (p == null) return;
    final users = state.assignments.values.where((a) => a.programId == id);
    if (users.isNotEmpty) {
      throw GymRule(
        '${Fmt.count(users.length, 'member')} still ${users.length == 1 ? 'follows' : 'follow'} it. Move them first.',
      );
    }
    set(
      state.copyWith(
        programs: [
          for (final x in state.programs)
            if (x.id != id) x,
        ],
      ),
    );
    log(AuditKind.training, 'Deleted the programme ${p.name}');
  }

  /// Notes only staff can see, such as injuries.
  void saveClientNotes(String memberId, String notes) {
    need(Permission.viewProgress);
    setProfile(state.profileOf(memberId).copyWith(notes: notes.trim()));
    log(
      AuditKind.training,
      'Updated the notes on ${state.person(memberId).name}',
    );
  }

  void logBody({
    required double kg,
    double? fat,
    double? waist,
    double? chest,
    double? arm,
    double? thigh,
    String? memberId,
  }) {
    final id = memberId ?? me.id;
    needFor(id, Permission.viewProgress);
    final t = now();
    bool today(BodyEntry b) => b.memberId == id && sameDay(b.on, t);
    // Once a day: weighing again corrects the first number.
    final old = state.body.where(today).lastOrNull;
    set(
      state.copyWith(
        body: [
          for (final b in state.body)
            if (!today(b)) b,
          BodyEntry(
            id: old?.id ?? newId('b'),
            memberId: id,
            on: t,
            kg: kg,
            fat: fat ?? old?.fat,
            waist: waist ?? old?.waist,
            chest: chest ?? old?.chest,
            arm: arm ?? old?.arm,
            thigh: thigh ?? old?.thigh,
          ),
        ],
      ),
    );
  }

  // Food ---------------------------------------------------------------------

  MealEntry logMeal(
    String foodId,
    MealSlot slot, {
    double qty = 1,
    DateTime? at,
  }) {
    final entry = MealEntry(
      id: newId('e'),
      memberId: me.id,
      at: at ?? now(),
      slot: slot,
      foodId: foodId,
      qty: qty,
      logged: now(),
    );
    final later = state.meals.takeWhile((m) => m.at.isAfter(entry.at)).length;
    set(state.copyWith(meals: [...state.meals]..insert(later, entry)));
    checkAwards(me.id, quiet: true);
    return entry;
  }

  /// Changes how much of something was eaten. Zero takes it off the day.
  void changeMeal(String id, double qty) {
    if (qty <= 0) return removeMeal(id);
    set(
      state.copyWith(
        meals: [
          for (final m in state.meals)
            m.id == id && m.memberId == me.id ? m.copyWith(qty: qty) : m,
        ],
      ),
    );
  }

  void removeMeal(String id) => set(
    state.copyWith(
      meals: [
        for (final m in state.meals)
          if (m.id != id || m.memberId != me.id) m,
      ],
    ),
  );

  /// Adds water for today. Negative takes some back.
  void addWater(int ml) {
    final key = dayKey(me.id, now());
    final next = ((state.water[key] ?? 0) + ml).clamp(0, 9000);
    set(state.copyWith(water: {...state.water, key: next}));
  }

  void saveDiet(DietPlan plan) {
    need(Permission.editDiets);
    set(
      state.copyWith(
        diets: {
          ...state.diets,
          plan.memberId: plan.copyWith(authorId: me.id, updated: now()),
        },
      ),
    );
    tell(
      plan.memberId,
      '${me.firstName} updated your meal plan',
      body:
          '${Fmt.number(plan.target.kcal.round())} kcal, ${plan.target.protein.round()} g protein',
      kind: NoticeKind.food,
      route: '/member/fuel',
    );
    log(
      AuditKind.training,
      'Updated the meal plan of ${state.person(plan.memberId).name}',
    );
  }

  void addDietNote(String memberId, String text) {
    need(Permission.viewMeals);
    if (text.trim().isEmpty) throw const GymRule('Write something first.');
    final note = DietNote(
      id: newId('n'),
      memberId: memberId,
      by: me.id,
      at: now(),
      text: text.trim(),
    );
    set(state.copyWith(dietNotes: [note, ...state.dietNotes]));
    tell(
      memberId,
      '${me.firstName} reviewed your food',
      body: text.trim(),
      kind: NoticeKind.food,
      route: '/member/fuel',
    );
  }
}

/// A set in words: "80 kg for 5", "12 reps", "45 seconds".
String setText(LoggedSet s) {
  final e = exerciseById(s.exerciseId);
  if (e.timed) {
    return s.reps < 60
        ? '${s.reps} seconds'
        : '${Fmt.clockTime(Duration(seconds: s.reps))} minutes';
  }
  return s.kg == 0 ? Fmt.count(s.reps, 'rep') : '${Fmt.kg(s.kg)} for ${s.reps}';
}

/// Name of a food entry with its amount.
String mealText(MealEntry m) {
  final f = foodById(m.foodId);
  return m.qty == 1 ? f.name : '${Fmt.plain(m.qty)} × ${f.name}';
}
