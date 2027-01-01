import 'dart:math' as math;

import '../../core/format.dart';
import '../../domain/domain.dart';
import '../gym_queries.dart';
import '../gym_state.dart';
import 'catalog.dart';
import 'people_seed.dart';

/// Builds a believable club around the moment [t]. The same moment always gives
/// the same club, so tests can rely on it.
GymState seedGym(DateTime t) => _Seeder(t).build();

/// A hash that is the same on every platform and run.
int _seedOf(String s) =>
    s.codeUnits.fold(17, (h, c) => (h * 31 + c) & 0x3fffffff);

/// How many people are usually inside at each hour of a weekday.
const _crowdByHour = [
  2, 1, 1, 1, 2, 9, 20, 26, 22, 15, 11, 10, //
  12, 11, 9, 11, 17, 27, 34, 33, 24, 14, 7, 4,
];

/// A typical head count at [t].
int typicalCrowd(DateTime t) {
  final hour = _crowdByHour[t.hour];
  final next = _crowdByHour[(t.hour + 1) % 24];
  final v = hour + (next - hour) * t.minute / 60;
  return (v * (t.weekday > 5 ? .72 : 1)).round();
}

/// The people who bring the demo to life. The demo member and everyone who signs
/// up later only do what you make them do.
final demoCrowd = {
  for (final (name, _) in seedMembers.skip(1)) _memberId(name),
};

String _memberId(String name) => 'm_${name.split(' ').first.toLowerCase()}';

/// How many classes a week someone likes to take.
int _classesAWeek(String id) =>
    const [0, 0, 1, 2, 2, 3, 3, 3, 4, 5][_seedOf('$id classes') % 10];

/// Adds sessions for the two weeks after [t] that the timetable calls for and
/// that do not exist yet. The crowd books the way people do: as often as they
/// like to, once a day, the sooner the class the more of them, and only what
/// their plan covers.
List<ClassSession> extendTimetable(
  GymState g,
  DateTime t, {
  int from = 0,
  int days = 14,
  Set<String> except = const {},
}) {
  final have = {for (final s in g.sessions) s.id};
  final busy = <(String, DateTime), List<Appointment>>{};
  for (final a in g.appointments) {
    (busy[(a.memberId, dayOf(a.start))] ??= []).add(a);
  }
  // Classes taken per person in the week that is being filled.
  final taken = <String, int>{};
  void count(ClassSession s) {
    for (final id in s.booked) {
      taken.update(id, (n) => n + 1, ifAbsent: () => 1);
    }
  }

  final crowd = [
    for (final p in g.members)
      if (demoCrowd.contains(p.id) && !except.contains(p.id)) p,
  ];
  final first = DateTime(t.year, t.month, t.day + from);
  g.sessions.where((s) => !s.start.isBefore(weekOf(first))).forEach(count);

  final added = <ClassSession>[];
  for (var d = from; d < days; d++) {
    final day = DateTime(t.year, t.month, t.day + d);
    if (day.weekday == 1) taken.clear();
    final rng = math.Random(_seedOf('classes ${dayKey('', day)}'));
    final open =
        <({ClassSlot slot, ClassType type, DateTime start, double pull})>[
          for (final slot in g.slots)
            if (slot.weekday == day.weekday &&
                !have.contains(sessionId(slot, day)))
              (
                slot: slot,
                type: g.classType(slot.typeId),
                start: DateTime(day.year, day.month, day.day, 0, slot.minute),
                pull:
                    (slot.minute >= 1020
                        ? .8
                        : slot.minute < 600
                        ? .6
                        : .42) *
                    const [.75, .9, 1.0, 1.15, 1.7][_seedOf(slot.id) % 5],
              ),
        ];
    if (open.isEmpty) continue;
    final booked = [for (final _ in open) <String>[]];
    final waiting = [for (final _ in open) <String>[]];
    final going = {for (final s in g.sessionsOn(day)) ...s.booked};
    final early = d <= 1 ? 1.0 : math.max(.3, 1.05 - d * .06);
    for (final p in [...crowd]..shuffle(rng)) {
      if (going.contains(p.id)) continue;
      final left = _classesAWeek(p.id) - (taken[p.id] ?? 0);
      if (rng.nextDouble() > left / (8 - day.weekday) * early) continue;
      final plan = g.memberships[p.id];
      if (plan == null || plan.frozenSince != null) continue;
      final offPeak = plan.planId == 'offpeak';
      // Each class they could take, by how much they feel like it.
      final wish = [
        for (final (i, c) in open.indexed)
          if (c.start.isAfter(plan.end) ||
              c.start.isBefore(p.joined) ||
              waiting[i].length > 2 ||
              (offPeak &&
                  (day.weekday > 5 ||
                      c.slot.minute < 600 ||
                      c.slot.minute >= 960)) ||
              (busy[(p.id, day)] ?? const []).any(
                (a) =>
                    a.status != AppointmentStatus.cancelled &&
                    a.start.isBefore(
                      c.start.add(Duration(minutes: c.type.minutes)),
                    ) &&
                    c.start.isBefore(a.end),
              ))
            0.0
          else
            c.pull *
                c.type.capacity *
                (_seedOf('${p.id} ${c.type.id}') % 3 == 0 ? 2.5 : 1),
      ];
      var at = rng.nextDouble() * wish.fold(0.0, (s, w) => s + w);
      if (at == 0) continue;
      final pick = wish.indexWhere((w) => (at -= w) < 0);
      if (pick < 0) continue;
      final full = booked[pick].length >= open[pick].type.capacity;
      (full ? waiting : booked)[pick].add(p.id);
    }
    for (final (i, c) in open.indexed) {
      final end = c.start.add(Duration(minutes: c.type.minutes));
      final over = end.isBefore(t);
      // The demo trainer starts their own classes.
      final on =
          !over && !c.start.isAfter(t) && c.slot.trainerId != Persona.trainer;
      final session = ClassSession(
        id: sessionId(c.slot, day),
        slotId: c.slot.id,
        typeId: c.slot.typeId,
        trainerId: c.slot.trainerId,
        start: c.start,
        minutes: c.type.minutes,
        capacity: c.type.capacity,
        booked: booked[i],
        waitlist: waiting[i],
        attended: over || on
            ? [
                for (final b in booked[i])
                  if (rng.nextDouble() < .9) b,
              ]
            : const [],
        status: over
            ? SessionStatus.done
            : on
            ? SessionStatus.live
            : SessionStatus.scheduled,
      );
      count(session);
      added.add(session);
    }
  }
  return [...g.sessions, ...added]..sort((a, b) => a.start.compareTo(b.start));
}

/// Clients of the demo trainer and of the demo nutritionist.
final _lookedAfter = {..._Seeder._meeraClients, ..._Seeder._ananyaClients};

/// Id of a class on one day of the timetable.
String sessionId(ClassSlot slot, DateTime day) =>
    '${slot.id}_${day.year}${day.month.toString().padLeft(2, '0')}${day.day.toString().padLeft(2, '0')}';

/// Lets a plausible crowd in, for the first start and after a long break:
/// whoever is in a class right now, and others who were not in yet today.
List<Visit> arrivals(GymState g, DateTime t) {
  final rng = math.Random(t.millisecondsSinceEpoch ~/ 60000);
  final inside = {for (final v in g.inside) v.personId};
  final wasIn = {for (final v in g.visitsOn(t)) v.personId};
  final out = <Visit>[];
  void enter(String id, DateTime at, Zone zone) {
    if (!demoCrowd.contains(id) || !inside.add(id)) return;
    out.add(
      Visit(
        id: 'v_in_${t.millisecondsSinceEpoch ~/ 1000}_${out.length}',
        personId: id,
        inAt: at.isAfter(t) ? t : at,
        zone: zone,
      ),
    );
  }

  for (final s in g.sessionsOn(t)) {
    final soon = s.start.difference(t).inMinutes;
    if (soon > 12 || t.difference(s.end).inMinutes > 15) continue;
    final here = s.attended.isEmpty ? s.booked : s.attended;
    for (final id in here) {
      enter(
        id,
        s.start.subtract(Duration(minutes: 13 + rng.nextInt(9))),
        s.isOnAt(t) ? g.classType(s.typeId).zone : Zone.lockers,
      );
    }
  }
  final pool = [
    for (final p in g.members)
      if (!inside.contains(p.id) &&
          !wasIn.contains(p.id) &&
          g.membershipState(p.id).canEnter)
        p.id,
  ]..shuffle(rng);
  // Half of the people the demo roles look after are around.
  final known = {
    for (final id in pool)
      if (_lookedAfter.contains(id) && rng.nextBool()) id,
  };
  final need = (typicalCrowd(t) - inside.length).clamp(0, pool.length);
  for (final (i, id) in {...known, ...pool}.take(need).indexed) {
    enter(
      id,
      t.subtract(Duration(minutes: 2 + rng.nextInt(70), seconds: i % 60)),
      randomZone(rng),
    );
  }
  return out;
}

/// Where people usually are.
Zone randomZone(math.Random rng) {
  final r = rng.nextDouble();
  return switch (r) {
    < .26 => Zone.strength,
    < .44 => Zone.platforms,
    < .62 => Zone.cardio,
    < .78 => Zone.machines,
    < .88 => Zone.studio,
    < .94 => Zone.recovery,
    < .98 => Zone.lockers,
    _ => Zone.frontDesk,
  };
}

class _Seeder {
  _Seeder(this.t) : today = DateTime(t.year, t.month, t.day);

  final DateTime t;
  final DateTime today;
  final rng = math.Random(20);
  int _n = 0;

  String _id(String prefix) => '${prefix}_s${(_n++).toRadixString(36)}';
  DateTime _day(int offset, [int hour = 0, int minute = 0]) =>
      DateTime(today.year, today.month, today.day + offset, hour, minute);
  T _pick<T>(List<T> from) => from[rng.nextInt(from.length)];

  /// The latest of a few moments that lies in the past.
  DateTime _ago(int minutes) => t.subtract(Duration(minutes: minutes));

  late final List<String> ids = [
    for (final (name, _) in seedMembers) _memberId(name),
  ];

  /// Everyone has their own dice, so adding a person does not change the others.
  final _dice = <String, math.Random>{};
  math.Random _of(String id) => _dice[id] ??= math.Random(_seedOf(id));

  static const _quiet = {
    'm_manish',
    'm_tarun',
    'm_esha',
    'm_sahil',
    'm_chetan',
    'm_garima',
    'm_ujjwal',
    'm_fiona',
  };
  static const _expired = {'m_gaurav', 'm_jatin', 'm_charu', 'm_xavier'};
  static const _frozen = {'m_lakshmi', 'm_leo'};
  static const _ending = {
    'm_rohan',
    'm_ishita',
    'm_daniel',
    'm_shreya',
    'm_yash',
    'm_akash',
    'm_nadia',
    'm_parth',
    'm_usha',
  };
  static const _meeraClients = [
    'm_aarav',
    'm_priya',
    'm_rohan',
    'm_sneha',
    'm_fatima',
    'm_vikram',
    'm_neha',
    'm_samuel',
  ];
  static const _ananyaClients = [
    'm_aarav',
    'm_priya',
    'm_divya',
    'm_ishita',
    'm_omar',
    'm_geeta',
  ];

  GymState build() {
    final memberships = _memberships();
    final people = _people(memberships);
    final profiles = _profiles();
    final workouts = _workouts();
    final payments = _payments(memberships, people);
    final expenses = _expenses();

    var g = GymState(
      info: const GymInfo(),
      access: defaultAccess,
      people: people,
      profiles: profiles,
      staff: {for (final s in seedStaff) s.id: s.work},
      plans: seedPlans,
      memberships: memberships,
      payments: payments,
      invoices: _invoices(),
      promos: _promos(),
      expenses: expenses,
      months: _months(payments, expenses, people, memberships),
      products: seedProducts,
      visits: const [],
      traffic: _traffic(),
      lockers: [
        for (var i = 1; i <= 60; i++)
          Locker(number: i, broken: i == 17 || i == 44),
      ],
      classTypes: seedClassTypes,
      slots: [
        for (final (i, (day, minute, type, trainer)) in seedTimetable.indexed)
          ClassSlot(
            id: 'slot$i',
            typeId: type,
            trainerId: trainer,
            weekday: day,
            minute: minute,
          ),
      ],
      sessions: const [],
      appointments: _appointments(),
      programs: seedPrograms,
      assignments: _assignments(workouts),
      workouts: workouts,
      body: _body(),
      meals: _meals(),
      water: _water(),
      diets: _diets(),
      dietNotes: _dietNotes(),
      leads: _leads(),
      handover: _handover(),
      machines: _machines(),
      tickets: _tickets(),
      rounds: _rounds(),
      feed: _feed(),
      challenges: _challenges(),
      messages: _messages(),
      notices: _notices(),
      announcements: _announcements(),
      reviews: _reviews(),
      awards: _awards(),
      audit: _audit(),
    );
    g = g.copyWith(
      sessions: _withDemoBookings(
        extendTimetable(g, t, from: -14, except: _quiet),
      ),
    );
    g = g.copyWith(visits: _visits(g));
    g = g.copyWith(
      visits: [...arrivals(g, t), ...g.visits]
        ..sort((a, b) => b.inAt.compareTo(a.inAt)),
    );
    return g.copyWith(lockers: _fillLockers(g));
  }

  // People -------------------------------------------------------------------

  List<Person> _people(Map<String, Membership> memberships) => [
    for (final s in seedStaff)
      Person(
        id: s.id,
        name: s.name,
        role: s.role,
        look: s.look,
        bio: s.bio,
        joined: _day(-365 * s.work.years + rng.nextInt(200)),
        phone: _phone(),
        email: '${s.name.split(' ').first.toLowerCase()}@knurl.example',
      ),
    Person(
      id: Persona.guest,
      name: 'Zoya Kapoor',
      role: Role.guest,
      look: seedGuestLook,
      joined: _ago(35),
      phone: _phone(),
      email: 'zoya@mail.example',
    ),
    for (final (i, (name, look)) in seedMembers.indexed)
      Person(
        id: ids[i],
        name: name,
        role: Role.member,
        look: look,
        // Nobody had a plan before they joined.
        joined: i == 0 || ids[i] == 'm_mira' || _isNew(i)
            ? memberships[ids[i]]!.start
            : memberships[ids[i]]!.start.subtract(
                Duration(days: 30 + _of(ids[i]).nextInt(600)),
              ),
        phone: _phone(_of(ids[i])),
        email:
            '${name.toLowerCase().replaceAll(RegExp('[^a-z]+'), '.')}@mail.example',
      ),
  ];

  /// Joined in the last few weeks.
  bool _isNew(int i) => i % 9 == 4 && !_frozen.contains(ids[i]);

  /// Indian mobile numbers never start with 5, so nobody owns these.
  String _phone([math.Random? dice]) {
    final r = dice ?? rng;
    String n(int len) => List.generate(len, (_) => r.nextInt(10)).join();
    return '+91 555${n(2)} ${n(5)}';
  }

  Map<String, MemberProfile> _profiles() {
    final trainers = [
      for (final s in seedStaff)
        if (s.role == Role.trainer) s.id,
    ];
    return {
      Persona.guest: const MemberProfile(id: Persona.guest),
      for (final (i, id) in ids.indexed)
        id: MemberProfile(
          id: id,
          goal: Goal.values[(i * 3 + i ~/ 5) % Goal.values.length],
          level: Level.values[(i * 7 + 1) % 3],
          eating: Eating.values[(i * 5 + 2) % 4],
          trainerId: _meeraClients.contains(id)
              ? Persona.trainer
              : i % 3 == 0
              ? trainers[1 + i % (trainers.length - 1)]
              : null,
          nutritionistId: _ananyaClients.contains(id)
              ? Persona.nutritionist
              : null,
          heightCm: 154 + _of(id).nextInt(34),
          targetKg: (54 + _of(id).nextInt(30)).toDouble(),
          birthYear: t.year - 19 - _of(id).nextInt(36),
          weeklyGoal: 2 + i % 3,
          xp: 300 + _of(id).nextInt(4200),
          ptCredits: _meeraClients.contains(id) ? 2 + _of(id).nextInt(8) : 0,
          emergency: i % 4 == 0 ? 'Family, ${_phone(_of(id))}' : '',
          notes: switch (i) {
            1 => 'Old ankle sprain on the left. No jumping for now.',
            3 => 'Nervous about the barbell. Start with the technique bar.',
            5 => 'Prefers the platform in the corner.',
            7 => 'Shoulder surgery in 2024. Keep pressing light.',
            _ => '',
          },
        ),
      Persona.member: const MemberProfile(
        id: Persona.member,
        goal: Goal.stronger,
        level: Level.intermediate,
        trainerId: Persona.trainer,
        nutritionistId: Persona.nutritionist,
        heightCm: 178,
        targetKg: 77,
        birthYear: 1996,
        weeklyGoal: 4,
        xp: 3380,
        ptCredits: 3,
        emergency: 'Kiran Mehta, +91 55520 48113',
        notes: 'Left knee clicks on deep squats. Warm up hips first.',
      ),
    };
  }

  Map<String, Membership> _memberships() {
    final out = <String, Membership>{};
    for (final (i, id) in ids.indexed) {
      final plan = switch (i % 10) {
        0 || 4 || 7 => seedPlans[2],
        1 || 6 => seedPlans[3],
        2 || 5 || 8 => seedPlans[1],
        3 => seedPlans[0],
        _ => seedPlans[4],
      };
      final length = plan.months * 30;
      final r = _of(id);
      final int left;
      if (_expired.contains(id)) {
        left = -2 - r.nextInt(16);
      } else if (_ending.contains(id)) {
        left = 1 + r.nextInt(8);
      } else if (_isNew(i)) {
        left = length - 1 - r.nextInt(math.min(26, length - 11));
      } else {
        left = 11 + r.nextInt(math.max(1, length - 12));
      }
      // These two joined as the sign-ups and the community page say.
      final since = switch (id) {
        'm_mira' => 1,
        'm_arjun' => 17,
        _ => length - left,
      };
      out[id] = Membership(
        memberId: id,
        planId: plan.id,
        start: _day(-since),
        end: _day(length - since, 23, 59),
        freezeDaysLeft: plan.freezeDays,
        guestPassesLeft: plan.guestPasses,
        autoRenew: i % 3 != 0 && !_ending.contains(id),
        frozenSince: _frozen.contains(id) ? _day(-4) : null,
        frozenUntil: _frozen.contains(id) ? _day(6) : null,
      );
    }
    out[Persona.member] = Membership(
      memberId: Persona.member,
      planId: 'halfyear',
      start: _day(-127),
      end: _day(55, 23, 59),
      freezeDaysLeft: 15,
      guestPassesLeft: 2,
    );
    return out;
  }

  // Training -----------------------------------------------------------------

  /// Training days of the demo member: Monday, Wednesday, Friday, Saturday.
  static const _myDays = {1, 3, 5, 6};

  List<WorkoutLog> _workouts() {
    final out = <WorkoutLog>[];
    final ppl = seedPrograms[1];

    // The demo member: sixteen weeks, steady progress, one week off sick.
    final days = [
      for (var d = -112; d < 0; d++)
        if (_myDays.contains(_day(d).weekday) &&
            !(d > -52 && d <= -45 && d % 2 == 0))
          d,
    ];
    final best = <String, double>{};
    for (final (i, d) in days.indexed) {
      // Counted back from today so that push day is always next.
      final index =
          (ppl.days.length * 100 - (days.length - i)) % ppl.days.length;
      out.add(
        _session(
          Persona.member,
          ppl,
          index,
          _day(d, 18, 5 + (i * 7) % 35),
          .74 + .26 * (i + 1) / days.length,
          best,
        ),
      );
    }

    for (final (c, id) in _meeraClients.skip(1).indexed) {
      final program = seedPrograms[[0, 1, 0, 2, 3, 2, 1][c]];
      final scale = .55 + .09 * (c % 5);
      final mine = <String, double>{};
      var n = 0;
      for (var d = -40 + c; d < 0; d += 2 + (c + n) % 3) {
        out.add(
          _session(
            id,
            program,
            n % program.days.length,
            _day(d, 7 + (c * 3) % 12, 10),
            scale * (.85 + .15 * (40 + d) / 40),
            mine,
          ),
        );
        n++;
      }
    }
    // A few others, so the rankings are not empty.
    for (final (c, id) in ids.skip(9).take(26).indexed) {
      final program = seedPrograms[c % 4];
      final mine = <String, double>{};
      for (var d = -28 + c % 5; d < 0; d += 3 + c % 4) {
        out.add(
          _session(
            id,
            program,
            (d + 60) % program.days.length,
            _day(d, 6 + (c * 5) % 14, 20),
            .5 + .06 * (c % 7),
            mine,
            light: true,
          ),
        );
      }
    }
    return out..sort((a, b) => b.start.compareTo(a.start));
  }

  WorkoutLog _session(
    String who,
    Program program,
    int index,
    DateTime start,
    double scale,
    Map<String, double> best, {
    bool light = false,
  }) {
    final day = program.days[index];
    final sets = <LoggedSet>[];
    for (final item in light ? day.items.take(3) : day.items) {
      final step = item.kg >= 30 ? 2.5 : 1.0;
      final kg = (item.kg * scale / step).round() * step;
      for (var s = 0; s < item.sets; s++) {
        final tired = s == item.sets - 1 && rng.nextDouble() < .4 ? 1 : 0;
        final reps = math.max(
          3,
          item.reps - tired + (rng.nextDouble() < .12 ? 1 : 0),
        );
        final set = LoggedSet(exerciseId: item.exerciseId, kg: kg, reps: reps);
        final before = best[item.exerciseId];
        final score = kg == 0 ? reps.toDouble() : set.oneRepMax;
        final record = before != null && score > before + .01;
        if (before == null || record) best[item.exerciseId] = score;
        sets.add(
          LoggedSet(
            exerciseId: item.exerciseId,
            kg: kg,
            reps: reps,
            record: record,
          ),
        );
      }
    }
    return WorkoutLog(
      id: _id('w'),
      memberId: who,
      name: day.name,
      start: start,
      minutes: day.minutes + rng.nextInt(14) - 5,
      sets: sets,
      feel: 2 + rng.nextInt(4),
      programId: program.id,
    );
  }

  Map<String, Assignment> _assignments(List<WorkoutLog> logs) {
    final out = <String, Assignment>{};
    for (final w in logs) {
      if (w.programId == null || out.containsKey(w.memberId)) continue;
      final mine = logs.where((l) => l.memberId == w.memberId).toList();
      out[w.memberId] = Assignment(
        memberId: w.memberId,
        programId: w.programId!,
        by: _meeraClients.contains(w.memberId) ? Persona.trainer : w.memberId,
        start: mine.last.start,
        done: mine.length,
      );
    }
    final ppl = seedPrograms[1];
    final n = out[Persona.member]!.done;
    // Week three of a fresh block, push day next.
    out[Persona.member] = Assignment(
      memberId: Persona.member,
      programId: ppl.id,
      by: Persona.trainer,
      start: _day(-16),
      done: math.min(n, ppl.days.length * 2),
    );
    return out;
  }

  List<BodyEntry> _body() {
    final out = <BodyEntry>[
      for (var w = 16; w >= 0; w--)
        BodyEntry(
          id: _id('b'),
          memberId: Persona.member,
          on: _day(-w * 7 - 1, 7, 30),
          kg: double.parse(
            (83.6 - (16 - w) * .29 + math.sin(w * 1.7) * .35).toStringAsFixed(
              1,
            ),
          ),
          fat: w % 4 == 0
              ? double.parse((22.4 - (16 - w) * .24).toStringAsFixed(1))
              : null,
          waist: w % 4 == 0
              ? double.parse((91.5 - (16 - w) * .36).toStringAsFixed(1))
              : null,
          chest: w % 4 == 0
              ? double.parse((101 + (16 - w) * .11).toStringAsFixed(1))
              : null,
          arm: w % 4 == 0
              ? double.parse((34.2 + (16 - w) * .08).toStringAsFixed(1))
              : null,
          thigh: w % 4 == 0
              ? double.parse((57.5 + (16 - w) * .06).toStringAsFixed(1))
              : null,
        ),
    ];
    for (final (i, id) in {
      ..._meeraClients.skip(1),
      ..._ananyaClients.skip(1),
    }.indexed) {
      final base = 58.0 + i * 4.2;
      for (var w = 6; w >= 0; w--) {
        out.add(
          BodyEntry(
            id: _id('b'),
            memberId: id,
            on: _day(-w * 7 - 2, 8),
            kg: double.parse(
              (base -
                      (6 - w) * (i.isEven ? .3 : -.12) +
                      math.sin(w * 2.1 + i) * .3)
                  .toStringAsFixed(1),
            ),
          ),
        );
      }
    }
    return out..sort((a, b) => a.on.compareTo(b.on));
  }

  // Attendance ---------------------------------------------------------------

  /// Everybody who trained, took a class or had a session was in the club that
  /// day. On other days people come as often as they usually do.
  List<Visit> _visits(GymState g) {
    final out = <Visit>[];
    final taken = <(String, DateTime)>{};
    void add(String who, DateTime inAt, int minutes, {Zone? zone, String? by}) {
      if (!taken.add((who, dayOf(inAt)))) return;
      // Still in there: [arrivals] does those.
      if (inAt.add(Duration(minutes: minutes)).isAfter(t)) return;
      out.add(
        Visit(
          id: _id('v'),
          personId: who,
          inAt: inAt,
          outAt: inAt.add(Duration(minutes: minutes)),
          zone: zone ?? randomZone(rng),
          by: by,
        ),
      );
    }

    for (final w in g.workouts) {
      add(
        w.memberId,
        w.start.subtract(const Duration(minutes: 9)),
        w.minutes + 18,
      );
    }
    for (final s in g.sessions) {
      // [arrivals] keeps people inside for a quarter of an hour after a class.
      final gone = t.difference(s.end).inMinutes > 15;
      for (final who in s.attended) {
        final inAt = s.start.subtract(Duration(minutes: 7 + rng.nextInt(12)));
        final stay = s.minutes + 25 + rng.nextInt(30);
        add(
          who,
          inAt,
          gone ? math.min(stay, t.difference(inAt).inMinutes - 1) : stay,
          zone: g.classType(s.typeId).zone,
        );
      }
    }
    for (final a in g.appointments) {
      if (a.status == AppointmentStatus.done) {
        add(
          a.memberId,
          a.start.subtract(const Duration(minutes: 8)),
          a.minutes + 30,
        );
      }
    }
    for (final (i, id) in ids.skip(1).indexed) {
      final joined = g.person(id).joined;
      final classes = _classesAWeek(id);
      final perWeek = math.max(1 + (i * 7 + 3) % 5, classes);
      final hour = const [6, 18, 19, 8, 17, 12, 20][i % 7];
      final stop = _quiet.contains(id)
          ? 13 + i % 9
          : _expired.contains(id)
          ? daysBetween(g.memberships[id]!.end, t)
          : _frozen.contains(id)
          ? 4
          : 0;
      for (var d = -30; d <= 0; d++) {
        if (-d < stop || _day(d, 23).isBefore(joined)) continue;
        // Classes are only known for the last two weeks.
        final rest = perWeek - (d >= -14 ? classes : 0);
        if (rng.nextDouble() > rest / 7) continue;
        add(
          id,
          _day(d, hour + rng.nextInt(2), rng.nextInt(60)),
          45 + rng.nextInt(50),
          by: rng.nextDouble() < .3 ? Persona.reception : null,
        );
      }
    }
    return out..sort((a, b) => b.inAt.compareTo(a.inAt));
  }

  /// How many people were inside, hour by hour, in the last ten weeks.
  List<DayTraffic> _traffic() => [
    for (var d = -70; d < 0; d++)
      DayTraffic(
        day: _day(d),
        hours: [
          for (var h = 0; h < 24; h++)
            (_crowdByHour[h] *
                    (_day(d).weekday > 5 ? .7 : 1) *
                    (.62 + rng.nextDouble() * .4) *
                    (1 + d / 420))
                .round(),
        ],
      ),
  ];

  List<Locker> _fillLockers(GymState g) {
    final who = [
      for (final v in g.inside)
        if (_seedOf(v.personId) % 5 < 3) v,
    ];
    final free = [
      for (final l in g.lockers)
        if (l.isFree) l.number,
    ]..shuffle(rng);
    final taken = {
      for (final (i, v) in who.take(free.length).indexed) free[i]: v,
    };
    return [
      for (final l in g.lockers)
        if (taken[l.number] case final v?)
          Locker(number: l.number, memberId: v.personId, since: v.inAt)
        else
          l,
    ];
  }

  // Classes and appointments --------------------------------------------------

  List<ClassSession> _withDemoBookings(List<ClassSession> sessions) {
    final out = [...sessions];
    final days = <DateTime>{};
    void join(bool Function(ClassSession s) test, {bool attended = false}) {
      bool fits(ClassSession s) => test(s) && !days.contains(dayOf(s.start));
      // The next one ahead, or the latest one behind.
      final i = attended ? out.lastIndexWhere(fits) : out.indexWhere(fits);
      if (i < 0) return;
      final s = out[i];
      days.add(dayOf(s.start));
      final booked = [...s.booked];
      if (booked.length >= s.capacity) booked.removeLast();
      out[i] = s.copyWith(
        booked: [...booked, Persona.member],
        attended: attended
            ? [
                for (final a in s.attended)
                  if (booked.contains(a)) a,
                Persona.member,
              ]
            : null,
      );
    }

    final soon = t.add(const Duration(hours: 3));
    join(
      (s) =>
          s.start.isAfter(soon) &&
          s.trainerId == Persona.trainer &&
          s.start.hour >= 16,
    );
    join(
      (s) =>
          s.start.isAfter(t.add(const Duration(days: 3))) &&
          s.typeId == 'mobility',
    );
    for (final type in ['boxing', 'strength_basics', 'yoga', 'mobility']) {
      join(
        (s) =>
            s.typeId == type &&
            s.status == SessionStatus.done &&
            // Classes are for the days between workouts.
            !_myDays.contains(s.start.weekday),
        attended: true,
      );
    }
    return out;
  }

  List<Appointment> _appointments() {
    final out = <Appointment>[];
    void add(
      String staff,
      String member,
      DateTime at, {
      AppointmentKind kind = AppointmentKind.training,
      AppointmentStatus? status,
      String focus = '',
      String note = '',
    }) => out.add(
      Appointment(
        id: _id('a'),
        staffId: staff,
        memberId: member,
        start: at,
        kind: kind,
        status:
            status ??
            (at.add(const Duration(hours: 1)).isBefore(t)
                ? AppointmentStatus.done
                : AppointmentStatus.confirmed),
        focus: focus,
        note: note,
      ),
    );

    const focus = [
      'Squat technique',
      'Upper body strength',
      'First pull-up',
      'Fat loss circuit',
      'Deadlift check',
      'Shoulder rehab',
    ];
    for (var d = -24; d <= 6; d++) {
      if (_day(d).weekday == 7) continue;
      final n = d <= 1 ? 3 : 2;
      for (var i = 0; i < n; i++) {
        // Thursday mornings start with a class.
        final hour = (_day(d).weekday == 4 ? [9, 11, 16] : [8, 10, 16])[i];
        add(
          Persona.trainer,
          _meeraClients[1 + (d + 30 + i * 2) % 7],
          _day(d, hour),
          focus: focus[(d + 30 + i) % focus.length],
          note: d < 0 && i == 0 ? 'Good session. Add 2.5 kg next time.' : '',
        );
      }
      if (d >= -14) {
        add(
          Persona.nutritionist,
          _ananyaClients[1 + (d + 20) % 5],
          _day(d, 11),
          kind: AppointmentKind.nutrition,
          focus: 'Weekly review',
        );
        if (d % 2 == 0) {
          add(
            Persona.nutritionist,
            _ananyaClients[1 + (d + 23) % 5],
            _day(d, 15),
            kind: AppointmentKind.nutrition,
            focus: 'Meal plan',
          );
        }
      }
      if (d % 2 == 0) {
        if (_day(d).weekday != 4) {
          add(
            't_kabir',
            ids[10 + (d + 40) % 20],
            _day(d, 15),
            focus: 'Strength block',
          );
        }
        if (_day(d).weekday != 5) {
          add(
            't_tara',
            ids[12 + (d + 40) % 20],
            _day(d, 12),
            focus: 'Lower back care',
          );
        }
      }
    }
    final next = _day(2).weekday == 7 ? 3 : 2;
    add(
      Persona.trainer,
      Persona.member,
      _day(next, 17),
      focus: 'Bench press setup',
    );
    add(
      Persona.trainer,
      Persona.member,
      _day(-9, 17),
      focus: 'Squat depth',
      note: 'Depth is there. Keep the brace until you are standing. Next: pause squats at 80 kg.',
    );
    add(
      Persona.nutritionist,
      Persona.member,
      _day(-12, 12),
      kind: AppointmentKind.nutrition,
      focus: 'First meal plan',
      note: 'Protein was low at breakfast. Plan updated.',
    );
    add(
      Persona.trainer,
      'm_sneha',
      _day(next, 11),
      status: AppointmentStatus.requested,
      focus: 'I want to learn the barbell squat',
    );
    add(
      Persona.trainer,
      'm_samuel',
      _day(next + 1, 9),
      status: AppointmentStatus.requested,
      focus: 'Deadlift over 180',
    );
    add(
      Persona.nutritionist,
      'm_geeta',
      _day(next, 16),
      kind: AppointmentKind.nutrition,
      status: AppointmentStatus.requested,
      focus: 'More energy in the afternoon',
    );
    return out..sort((a, b) => a.start.compareTo(b.start));
  }

  // Food ---------------------------------------------------------------------

  List<MealEntry> _meals() {
    final out = <MealEntry>[];
    void add(
      String who,
      DateTime at,
      MealSlot slot,
      String food, [
      double qty = 1,
    ]) {
      if (at.isAfter(t)) return;
      out.add(
        MealEntry(
          id: _id('e'),
          memberId: who,
          at: at,
          slot: slot,
          foodId: food,
          qty: qty,
        ),
      );
    }

    const mornings = [
      ['omelette', 'pb_toast', 'filter_coffee'],
      ['oats', 'whey', 'banana'],
      ['idli', 'boiled_eggs', 'filter_coffee'],
      ['poha', 'egg_whites', 'chai'],
    ];
    const lunches = [
      ['rice', 'chicken_curry', 'salad'],
      ['roti', 'dal', 'grilled_chicken'],
      ['brown_rice', 'rajma', 'curd'],
      ['chicken_wrap', 'chaas'],
    ];
    const snacks = [
      ['whey_milk', 'almonds'],
      ['greek_yoghurt', 'apple'],
      ['protein_bar', 'black_coffee'],
      ['sprouts', 'coconut_water'],
    ];
    const dinners = [
      ['roti', 'paneer_bhurji', 'veg_sabzi'],
      ['grilled_fish', 'quinoa_bowl'],
      ['tandoori_chicken', 'roti', 'salad'],
      ['khichdi', 'curd', 'boiled_eggs'],
    ];
    for (var d = -10; d <= 0; d++) {
      final i = d + 10;
      for (final f in mornings[i % 4]) {
        add(Persona.member, _day(d, 8, 10), MealSlot.breakfast, f);
      }
      for (final f in lunches[(i + 1) % 4]) {
        add(
          Persona.member,
          _day(d, 13, 15),
          MealSlot.lunch,
          f,
          f == 'rice' ? 1.5 : 1,
        );
      }
      for (final f in snacks[(i + 2) % 4]) {
        add(Persona.member, _day(d, 16, 40), MealSlot.snack, f);
      }
      if (i % 5 == 3) continue;
      for (final f in dinners[(i + 3) % 4]) {
        add(Persona.member, _day(d, 20, 45), MealSlot.dinner, f);
      }
    }
    const veg = [
      ['oats', 'banana'],
      ['upma', 'chai'],
      ['dal', 'rice', 'veg_sabzi'],
      ['palak_paneer', 'roti'],
      ['chana', 'chaas'],
      ['khichdi', 'curd'],
      ['tofu_stir_fry', 'brown_rice'],
      ['soup', 'veg_sandwich'],
    ];
    for (final (c, id) in _ananyaClients.skip(1).indexed) {
      for (var d = -7; d <= 0; d++) {
        if ((d + c) % 6 == 0) continue;
        for (final (s, slot) in MealSlot.values.indexed) {
          for (final f in veg[(c * 3 + d + 10 + s * 2) % veg.length]) {
            add(id, _day(d, [8, 13, 17, 20][s], 20), slot, f);
          }
        }
      }
    }
    return out..sort((a, b) => b.at.compareTo(a.at));
  }

  Map<String, int> _water() => {
    for (var d = -10; d < 0; d++)
      dayKey(Persona.member, _day(d)): 1750 + ((d * 7) % 6 + 6) % 6 * 250,
    dayKey(Persona.member, today): (t.hour.clamp(6, 21) - 6) ~/ 2 * 250,
    for (final id in _ananyaClients.skip(1))
      for (var d = -6; d <= 0; d++)
        dayKey(id, _day(d)): 1250 + rng.nextInt(6) * 250,
  };

  Map<String, DietPlan> _diets() => {
    Persona.member: DietPlan(
      memberId: Persona.member,
      authorId: Persona.nutritionist,
      target: const Macros(kcal: 2350, protein: 155, carbs: 255, fat: 70),
      waterMl: 3000,
      updated: _day(-12, 12, 40),
      note: 'Hit the protein first, the rest follows. Rice stays.',
      meals: const [
        PlannedMeal(
          slot: MealSlot.breakfast,
          title: 'Eggs and something slow',
          detail: 'Three eggs with toast, or oats with whey. 30 g protein either way.',
        ),
        PlannedMeal(
          slot: MealSlot.lunch,
          title: 'Rice, curry, salad',
          detail: 'A palm of chicken or fish, a fist of rice, two fists of vegetables.',
        ),
        PlannedMeal(
          slot: MealSlot.snack,
          title: 'Before training',
          detail: 'Banana and a shake, about an hour before you lift.',
        ),
        PlannedMeal(
          slot: MealSlot.dinner,
          title: 'Lighter plate',
          detail: 'Roti with paneer or fish. Finish two hours before bed.',
        ),
      ],
    ),
    for (final (i, id) in _ananyaClients.skip(1).take(3).indexed)
      id: DietPlan(
        memberId: id,
        authorId: Persona.nutritionist,
        target: Macros(
          kcal: 1700 + i * 150,
          protein: 95 + i * 10,
          carbs: 190 + i * 20,
          fat: 55 + i * 4,
        ),
        waterMl: 2500,
        updated: _day(-6 - i * 4, 15),
        note: 'Protein at every meal. Dal counts, paneer counts more.',
        meals: const [
          PlannedMeal(
            slot: MealSlot.breakfast,
            title: 'Upma or oats',
            detail: 'Add curd or a scoop of protein.',
          ),
          PlannedMeal(
            slot: MealSlot.lunch,
            title: 'Dal, sabzi, roti',
            detail: 'Two rotis, a full bowl of dal.',
          ),
          PlannedMeal(
            slot: MealSlot.dinner,
            title: 'Paneer or tofu',
            detail: 'With vegetables and a small portion of rice.',
          ),
        ],
      ),
  };

  List<DietNote> _dietNotes() => [
    DietNote(
      id: _id('n'),
      memberId: Persona.member,
      by: Persona.nutritionist,
      at: _day(-2, 17, 20),
      text: 'Four good protein days in a row. Dinner got skipped once, try the khichdi when you are short on time.',
    ),
    DietNote(
      id: _id('n'),
      memberId: Persona.member,
      by: Persona.nutritionist,
      at: _day(-8, 16),
      text: 'Nice start. Add a fruit with breakfast.',
    ),
    DietNote(
      id: _id('n'),
      memberId: 'm_priya',
      by: Persona.nutritionist,
      at: _day(-3, 12),
      text:
          'Iron is low on paper. Spinach and lemon at lunch, twice this week.',
    ),
  ];

  // Money --------------------------------------------------------------------

  /// Everything that was paid in the last two months, and how the demo member
  /// started.
  List<Payment> _payments(
    Map<String, Membership> memberships,
    List<Person> people,
  ) {
    final out = <Payment>[];
    final from = _day(-62);
    final who = {for (final p in people) p.id: p};
    void add(
      DateTime at,
      PayKind kind,
      PayMethod method,
      List<SaleLine> lines, {
      String? by,
      String? staff,
    }) {
      if (at.isAfter(t)) return;
      out.add(
        Payment(
          id: _id('p'),
          personId: by,
          who: who[by]?.name ?? 'Walk-in guest',
          amount: lines.fold(0, (s, l) => s + l.total),
          kind: kind,
          method: method,
          at: at,
          lines: lines,
          by: staff,
        ),
      );
    }

    // Plans: when they started, and each renewal before that.
    for (final m in memberships.values) {
      final plan = seedPlans.firstWhere((p) => p.id == m.planId);
      final length = daysBetween(m.start, m.end);
      final joined = dayOf(who[m.memberId]!.joined);
      for (
        var day = m.start;
        !day.isBefore(joined) && !day.isBefore(from);
        day = DateTime(day.year, day.month, day.day - length)
      ) {
        add(
          DateTime(
            day.year,
            day.month,
            day.day,
            9 + rng.nextInt(10),
            rng.nextInt(60),
          ),
          PayKind.membership,
          _pick(const [
            PayMethod.upi,
            PayMethod.upi,
            PayMethod.card,
            PayMethod.cash,
          ]),
          [SaleLine(name: '${plan.name} plan', qty: 1, price: plan.price)],
          by: m.memberId,
          staff: rng.nextBool() ? Persona.reception : null,
        );
      }
    }
    add(_day(-127, 11), PayKind.membership, PayMethod.upi, const [
      SaleLine(name: 'Six months plan', qty: 1, price: 11999),
    ], by: Persona.member);
    add(
      _day(-19, 18, 40),
      PayKind.training,
      PayMethod.card,
      const [SaleLine(name: 'Personal training', qty: 4, price: 1400)],
      by: Persona.member,
      staff: Persona.reception,
    );

    for (var d = -60; d <= 0; d++) {
      // The shop.
      final regulars = [
        for (final id in ids)
          if (who[id]!.joined.isBefore(_day(d))) id,
      ];
      for (var i = 4 + rng.nextInt(4); i > 0; i--) {
        final at = _day(d, 7 + rng.nextInt(14), rng.nextInt(60));
        add(
          at,
          PayKind.shop,
          _pick(PayMethod.values),
          [
            for (var l = 0; l < 1 + rng.nextInt(2); l++)
              () {
                final p = _pick(
                  rng.nextDouble() < .8
                      ? seedProducts.sublist(0, 8)
                      : seedProducts.sublist(8),
                );
                return SaleLine(
                  name: p.name,
                  qty: 1 + rng.nextInt(2),
                  price: p.price,
                  productId: p.id,
                );
              }(),
          ],
          by: _pick(regulars),
          staff: at.hour < 14 ? Persona.reception : 'r_nisha',
        );
      }
      // Training comes in packs of four, with the coach's own rate.
      if (_day(d).weekday < 7) {
        final (client, rate) = switch (d % 3) {
          0 => (ids[10 + (d + 90) % 20], 1300),
          _ => (_meeraClients[1 + rng.nextInt(7)], 1400),
        };
        add(
          _day(d, 16 + rng.nextInt(3), rng.nextInt(60)),
          PayKind.training,
          _pick(const [PayMethod.upi, PayMethod.card]),
          [SaleLine(name: 'Personal training', qty: 4, price: rate)],
          by: client,
        );
      }
      for (var i = rng.nextInt(4); i > 0; i--) {
        add(
          _day(d, 9 + rng.nextInt(10), rng.nextInt(60)),
          PayKind.dayPass,
          _pick(const [PayMethod.cash, PayMethod.upi]),
          const [SaleLine(name: 'Day pass', qty: 1, price: 399)],
          staff: Persona.reception,
        );
      }
    }
    return out..sort((a, b) => b.at.compareTo(a.at));
  }

  List<Invoice> _invoices() => [
    Invoice(
      id: _id('i'),
      memberId: 'm_gaurav',
      amount: 2499,
      reason: 'Monthly plan renewal',
      due: _day(-4),
    ),
    Invoice(
      id: _id('i'),
      memberId: 'm_jatin',
      amount: 2499,
      reason: 'Monthly plan renewal',
      due: _day(-1),
    ),
    Invoice(
      id: _id('i'),
      memberId: 'm_kavya',
      amount: 5200,
      reason: 'Personal training, 4 sessions',
      due: _day(3),
    ),
    Invoice(
      id: _id('i'),
      memberId: 'm_bilal',
      amount: 250,
      reason: 'Lost locker key',
      due: _day(5),
    ),
    Invoice(
      id: _id('i'),
      memberId: 'm_ritika',
      amount: 1800,
      reason: 'Nutrition consult',
      due: _day(8),
    ),
  ];

  List<Promo> _promos() => [
    Promo(
      id: 'GETAGRIP',
      percent: 15,
      ends: _day(18, 23, 59),
      used: 23,
      limit: 60,
    ),
    Promo(
      id: 'BRINGAFRIEND',
      percent: 10,
      ends: _day(90, 23, 59),
      used: 41,
      limit: 500,
    ),
    Promo(
      id: 'NEWYEAR',
      percent: 20,
      ends: _day(-12, 23, 59),
      used: 58,
      limit: 60,
      active: false,
    ),
  ];

  List<Expense> _expenses() {
    final out = <Expense>[];
    void add(DateTime on, String label, ExpenseKind kind, int amount) {
      if (!on.isAfter(t)) {
        out.add(
          Expense(
            id: _id('x'),
            label: label,
            kind: kind,
            amount: amount,
            on: on,
          ),
        );
      }
    }

    for (final back in [0, 1]) {
      DateTime on(int day) => DateTime(today.year, today.month - back, day, 11);
      add(on(1), 'Rent, The Old Foundry', ExpenseKind.rent, 145000);
      add(on(1), 'Cleaning crew', ExpenseKind.other, 26000);
      add(on(3), 'Shop restock', ExpenseKind.stock, 18400 + back * 2200);
      add(on(5), 'Electricity', ExpenseKind.power, 38200 - back * 1900);
      add(on(9), 'Instagram ads', ExpenseKind.marketing, 12000);
      add(on(14), 'Cables and pulleys', ExpenseKind.equipment, 7600);
      add(on(18), 'Water and gas', ExpenseKind.power, 9400);
      add(on(28), 'Salaries', ExpenseKind.pay, 525000);
    }
    return out..sort((a, b) => b.on.compareTo(a.on));
  }

  /// The closed months. The last one is added up from its payments, and the
  /// ones before it lead there.
  List<MonthFigures> _months(
    List<Payment> payments,
    List<Expense> expenses,
    List<Person> people,
    Map<String, Membership> memberships,
  ) {
    final start = monthOf(t);
    final before = DateTime(t.year, t.month - 1);
    bool lastMonth(DateTime d) => !d.isBefore(before) && d.isBefore(start);
    final earned = {for (final k in PayKind.values) k: 0};
    for (final p in payments) {
      if (lastMonth(p.at)) earned[p.kind] = earned[p.kind]! + p.amount;
    }
    final spent = [
      for (final e in expenses)
        if (lastMonth(e.on)) e.amount,
    ].fold(0, (a, b) => a + b);

    final joined = [
      for (final p in people)
        if (p.role == Role.member) p.joined,
    ];
    final gone = [
      for (final m in memberships.values)
        if (m.end.isBefore(t)) m.end,
    ];
    // How many people had a plan when last month closed.
    var members =
        ids.length -
        gone.length -
        joined.where((d) => !d.isBefore(start)).length +
        gone.where((d) => !d.isBefore(start)).length;

    // People join in January and disappear in May.
    double season(int month) => switch (month) {
      1 => 1.14,
      5 || 6 => .93,
      _ => 1.0,
    };
    double trend(int back) =>
        (1 - back * .027 + math.sin(back * 1.3) * .025) *
        season(DateTime(t.year, t.month - back).month);

    final out = <MonthFigures>[];
    for (var back = 1; back < 12; back++) {
      final month = DateTime(t.year, t.month - back);
      final scale = back == 1 ? 1.0 : trend(back) / trend(1);
      final came = back == 1
          ? joined.where(lastMonth).length
          : 9 + (back * 5) % 7 + (month.month == 1 ? 9 : 0);
      final left = back == 1
          ? 6 + gone.where(lastMonth).length
          : 5 + (back * 3) % 5 + (month.month == 5 ? 4 : 0);
      int v(int base) => back == 1 ? base : (base * scale / 100).round() * 100;
      out.add(
        MonthFigures(
          month: month,
          revenue: {for (final e in earned.entries) e.key: v(e.value)},
          expenses: back == 1
              ? spent
              : (spent * (1 - back * .006) / 100).round() * 100,
          members: members,
          joined: came,
          left: left,
        ),
      );
      members += left - came;
    }
    return out.reversed.toList();
  }

  // Front desk ----------------------------------------------------------------

  List<Lead> _leads() => [
    Lead(
      id: _id('l'),
      name: 'Zoya Kapoor',
      phone: '+91 55512 30981',
      email: 'zoya@mail.example',
      source: LeadSource.app,
      created: _ago(35),
      personId: Persona.guest,
      note: 'Signed up in the app.',
    ),
    Lead(
      id: _id('l'),
      name: 'Kunal Basu',
      phone: '+91 55517 44120',
      source: LeadSource.instagram,
      goal: Goal.muscle,
      created: _ago(190),
      note: 'Asked about personal training prices.',
    ),
    Lead(
      id: _id('l'),
      name: 'Anita Rozario',
      phone: '+91 55533 09412',
      source: LeadSource.walkIn,
      goal: Goal.leaner,
      created: _day(-1, 18, 20),
      stage: LeadStage.contacted,
      note: 'Works nearby, wants to come before 9.',
    ),
    Lead(
      id: _id('l'),
      name: 'Hamza Siddiqui',
      phone: '+91 55540 71263',
      source: LeadSource.referral,
      goal: Goal.stronger,
      created: _day(-2, 12),
      stage: LeadStage.contacted,
      note: 'Friend of Samuel.',
    ),
    Lead(
      id: _id('l'),
      name: 'Pallavi Shah',
      phone: '+91 55526 88034',
      source: LeadSource.app,
      goal: Goal.mobile,
      created: _day(-2, 9),
      stage: LeadStage.trial,
      trialAt: _slotToday(2),
      note: 'Back pain from desk work.',
    ),
    Lead(
      id: _id('l'),
      name: 'Ryan Coelho',
      phone: '+91 55519 25570',
      source: LeadSource.phone,
      goal: Goal.fitter,
      created: _day(-3, 15),
      stage: LeadStage.trial,
      trialAt: _slotToday(4),
    ),
    Lead(
      id: _id('l'),
      name: 'Megha Solanki',
      phone: '+91 55538 61209',
      source: LeadSource.referral,
      goal: Goal.leaner,
      created: _day(-4, 11),
      stage: LeadStage.trial,
      trialAt: _day(1, 18),
    ),
    Lead(
      id: _id('l'),
      name: 'Ishaan Grover',
      phone: '+91 55521 40877',
      source: LeadSource.instagram,
      goal: Goal.muscle,
      created: _day(-6, 17),
      stage: LeadStage.visited,
      trialAt: _day(-1, 19),
      note: 'Loved barbell club. Call back about the yearly plan.',
    ),
    Lead(
      id: _id('l'),
      name: 'Sunita Pawar',
      phone: '+91 55544 13390',
      source: LeadSource.walkIn,
      goal: Goal.fitter,
      created: _day(-9, 10),
      stage: LeadStage.visited,
      trialAt: _day(-5, 10),
    ),
    Lead(
      id: _id('l'),
      name: 'Mira Joseph',
      phone: '+91 55528 75511',
      source: LeadSource.app,
      created: _day(-14, 10),
      stage: LeadStage.joined,
      trialAt: _day(-12, 18),
      personId: 'm_mira',
    ),
    Lead(
      id: _id('l'),
      name: 'Arjun Naidu',
      phone: '+91 55531 20948',
      source: LeadSource.referral,
      goal: Goal.stronger,
      created: _day(-20, 10),
      stage: LeadStage.joined,
      personId: 'm_arjun',
    ),
    Lead(
      id: _id('l'),
      name: 'Nitin Wagh',
      phone: '+91 55536 90027',
      source: LeadSource.phone,
      created: _day(-18, 16),
      stage: LeadStage.lost,
      note: 'Moving to Pune.',
    ),
  ]..sort((a, b) => b.created.compareTo(a.created));

  /// A round time a few hours from now, but still today.
  DateTime _slotToday(int hours) {
    final h = math.min(21, t.hour + hours);
    return h <= t.hour ? _day(1, 10 + hours) : _day(0, h);
  }

  List<HandoverNote> _handover() => [
    HandoverNote(
      id: _id('h'),
      by: 'r_nisha',
      at: _day(-1, 21, 50),
      text: 'Locker 17 is stuck again, I told Ravi.',
    ),
    HandoverNote(
      id: _id('h'),
      by: 'r_nisha',
      at: _day(-1, 21, 40),
      text: 'Ishaan will call back about the yearly plan. Offer GETAGRIP.',
    ),
    HandoverNote(
      id: _id('h'),
      by: 'r_nisha',
      at: _day(-1, 20, 15),
      text: 'Trail mix is nearly out.',
    ),
    HandoverNote(
      id: _id('h'),
      by: Persona.reception,
      at: _day(-1, 13, 55),
      text: 'Cash counted and matched.',
      doneBy: 'r_nisha',
      doneAt: _day(-1, 14, 20),
    ),
  ];

  // Building ------------------------------------------------------------------

  List<Machine> _machines() => [
    for (final (i, (id, name, zone, every, uses)) in seedMachines.indexed)
      Machine(
        id: id,
        name: name,
        zone: zone,
        serviceEvery: every,
        usesPerDay: uses,
        installed: _day(-400 - (i * 97) % 1500),
        lastService: _day(
          -((every * (.15 + (i * 37 % 80) / 100)).round()) -
              (i == 11 || i == 26 ? every ~/ 2 : 0),
        ),
        status: switch (id) {
          'tread3' => MachineStatus.down,
          'cross' || 'icebath' => MachineStatus.watch,
          _ => MachineStatus.ok,
        },
      ),
  ];

  List<Ticket> _tickets() => [
    Ticket(
      id: _id('k'),
      title: 'Treadmill 3 stops by itself',
      detail: 'Ran for two minutes, then the belt stopped with error E07.',
      zone: Zone.cardio,
      machineId: 'tread3',
      priority: Priority.urgent,
      reporterId: 'm_priya',
      opened: _ago(160),
      status: TicketStatus.open,
      updates: [
        TicketUpdate(
          at: _ago(155),
          by: Persona.reception,
          text: 'Put the out of order sign on it.',
        ),
      ],
    ),
    Ticket(
      id: _id('k'),
      title: 'Cable crossover grinds on the left',
      detail: 'Feels rough above 30 kg.',
      zone: Zone.machines,
      machineId: 'cross',
      reporterId: 't_kabir',
      assigneeId: Persona.technician,
      opened: _day(-2, 19),
      started: _day(-1, 10),
      status: TicketStatus.waiting,
      updates: [
        TicketUpdate(
          at: _day(-1, 10, 30),
          by: Persona.technician,
          text: 'Pulley bearing is worn. New one ordered, arrives in two days.',
        ),
      ],
      cost: 1850,
    ),
    Ticket(
      id: _id('k'),
      title: 'Locker 17 will not open',
      zone: Zone.lockers,
      lockerNumber: 17,
      reporterId: 'r_nisha',
      assigneeId: Persona.technician,
      opened: _day(-1, 21, 45),
      started: _ago(70),
      status: TicketStatus.doing,
      updates: [
        TicketUpdate(
          at: _ago(70),
          by: Persona.technician,
          text: 'Lock is bent. Swapping it with the spare.',
        ),
      ],
    ),
    Ticket(
      id: _id('k'),
      title: 'Ice bath is not cold enough',
      detail: 'Showed 12 degrees this morning.',
      zone: Zone.recovery,
      machineId: 'icebath',
      reporterId: 't_tara',
      opened: _day(-1, 9),
      priority: Priority.normal,
    ),
    Ticket(
      id: _id('k'),
      title: 'Squeaky studio door',
      zone: Zone.studio,
      reporterId: 't_tara',
      opened: _day(-5, 11),
      priority: Priority.low,
    ),
    Ticket(
      id: _id('k'),
      title: 'Spin bike 7 pedal loose',
      zone: Zone.cardio,
      machineId: 'spin',
      reporterId: 't_lina',
      assigneeId: Persona.technician,
      opened: _day(-4, 20),
      started: _day(-3, 9),
      closed: _day(-3, 9, 40),
      status: TicketStatus.done,
      cost: 300,
      updates: [
        TicketUpdate(
          at: _day(-3, 9, 40),
          by: Persona.technician,
          text: 'New pedal, torqued and tested.',
        ),
      ],
    ),
    Ticket(
      id: _id('k'),
      title: 'Hot water weak in shower 2',
      zone: Zone.lockers,
      machineId: 'showers',
      reporterId: Persona.member,
      assigneeId: Persona.technician,
      opened: _day(-8, 19),
      started: _day(-7, 10),
      closed: _day(-7, 12),
      status: TicketStatus.done,
      updates: [
        TicketUpdate(
          at: _day(-7, 12),
          by: Persona.technician,
          text: 'Cleaned the shower head and the filter.',
        ),
      ],
    ),
  ]..sort((a, b) => b.opened.compareTo(a.opened));

  List<RoundCheck> _rounds() => [
    for (final (i, r) in seedRounds.indexed)
      RoundCheck(
        id: r.id,
        label: r.label,
        zone: r.zone,
        detail: r.detail,
        doneAt: i < 4 && t.hour >= 9
            ? _day(0, 8, 10 + i * 6)
            : _day(-1, 8, 10 + i * 6),
        doneBy: Persona.technician,
      ),
  ];

  // Community -----------------------------------------------------------------

  List<FeedPost> _feed() {
    List<String> cheers(int n) =>
        ([...ids.skip(1)]..shuffle(rng)).take(n).toList();
    return [
      FeedPost(
        id: _id('f'),
        authorId: 'm_samuel',
        at: _ago(55),
        kind: PostKind.record,
        text: 'Deadlift, 180 kg for 3. The whole platform area cheered.',
        cheers: cheers(14),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 'm_priya',
        at: _ago(190),
        kind: PostKind.workout,
        text: 'Full body B, 52 minutes. Legs are gone.',
        cheers: cheers(5),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 'm_sneha',
        at: _day(-1, 19, 30),
        kind: PostKind.badge,
        text: 'Earned Regular after 10 visits.',
        cheers: cheers(9),
      ),
      FeedPost(
        id: _id('f'),
        authorId: Persona.member,
        at: _day(-1, 19, 5),
        kind: PostKind.record,
        text: 'Back squat, 97.5 kg for 6.',
        cheers: cheers(11),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 'm_mira',
        at: _day(-1, 11),
        kind: PostKind.joined,
        text: 'Joined KNURL. Say hello!',
        cheers: cheers(17),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 't_kabir',
        at: _day(-2, 20),
        kind: PostKind.note,
        text: 'Barbell club broke the noise record again. Thank you, and sorry to the yoga class.',
        cheers: cheers(22),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 'm_harpreet',
        at: _day(-2, 8),
        kind: PostKind.milestone,
        text: '12 weeks in a row. Started with one class a week.',
        cheers: cheers(19),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 'm_fatima',
        at: _day(-3, 18),
        kind: PostKind.record,
        text: 'First pull-up. An actual pull-up.',
        cheers: cheers(31),
      ),
      FeedPost(
        id: _id('f'),
        authorId: 'm_vikram',
        at: _day(-4, 7),
        kind: PostKind.workout,
        text: 'Lean engine, lower body, 44 minutes before work.',
        cheers: cheers(4),
      ),
    ];
  }

  List<Challenge> _challenges() => [
    Challenge(
      id: 'c_tonnes',
      name: 'Move a truck',
      blurb: 'Lift 60 tonnes this month. That is a loaded truck, one set at a time.',
      metric: ChallengeMetric.volume,
      target: 60000,
      start: monthOf(t),
      end: DateTime(t.year, t.month + 1),
      joined: [
        Persona.member,
        'm_samuel',
        'm_priya',
        'm_rohan',
        'm_harpreet',
        'm_grace',
        'm_aditya',
        'm_nikhil',
        'm_omar',
      ],
    ),
    Challenge(
      id: 'c_visits',
      name: 'Twelve days',
      blurb: 'Show up on twelve different days this month.',
      metric: ChallengeMetric.visits,
      target: 12,
      start: monthOf(t),
      end: DateTime(t.year, t.month + 1),
      joined: [
        Persona.member,
        'm_sneha',
        'm_divya',
        'm_kavya',
        'm_neha',
        'm_pooja',
        'm_vikram',
        'm_ritika',
      ],
    ),
    Challenge(
      id: 'c_classes',
      name: 'Try everything',
      blurb: 'Take eight classes in four weeks. Yes, dance counts.',
      metric: ChallengeMetric.classes,
      target: 8,
      start: _day(-9),
      end: _day(19),
      joined: ['m_ishita', 'm_daniel', 'm_shreya', 'm_tanvi', 'm_meher'],
    ),
  ];

  List<Message> _messages() {
    final out = <Message>[];
    void say(
      String from,
      String to,
      DateTime at,
      String text, {
      bool seen = true,
    }) => out.add(
      Message(id: _id('g'), from: from, to: to, at: at, text: text, seen: seen),
    );
    const me = Persona.member;
    const meera = Persona.trainer;
    say(
      me,
      meera,
      _day(-3, 20, 10),
      'Squats felt heavy today. Should I drop the weight?',
    );
    say(
      meera,
      me,
      _day(-3, 20, 24),
      'Keep the weight, take 30 seconds more rest. Heavy is the point of week 2.',
    );
    say(me, meera, _day(-3, 20, 26), 'Got it. 97.5 it is.');
    say(
      meera,
      me,
      _ago(95),
      'Push day next. Try the bench with a one second pause on the first rep of every set.',
      seen: false,
    );
    say(
      Persona.nutritionist,
      me,
      _day(-2, 17, 25),
      'Left you a note on last week. Protein looks great.',
    );
    say(
      me,
      Persona.nutritionist,
      _day(-2, 18, 2),
      'Thanks! Is khichdi really enough for dinner?',
    );
    say(
      Persona.nutritionist,
      me,
      _day(-2, 18, 30),
      'With two eggs or a bowl of curd, yes.',
    );
    say(
      'm_sneha',
      meera,
      _ago(240),
      'Can we look at my squat this week?',
      seen: false,
    );
    say('m_priya', meera, _day(-1, 9), 'Ankle is fine after yesterday.');
    say(
      meera,
      'm_priya',
      _day(-1, 9, 12),
      'Good. We add box steps on Thursday.',
    );
    say('m_samuel', meera, _ago(50), '180 for 3!!', seen: false);
    say(
      'm_geeta',
      Persona.nutritionist,
      _ago(130),
      'I get so tired around 4. What should I eat?',
      seen: false,
    );
    say(
      'm_kavya',
      Persona.reception,
      _ago(80),
      'Is the sauna open tonight?',
      seen: false,
    );
    say(
      Persona.reception,
      Persona.guest,
      _ago(20),
      'Hi Zoya, welcome! Your first class is on us. Tell me if you want a tour.',
      seen: false,
    );
    say(
      Persona.technician,
      Persona.owner,
      _day(-1, 10, 35),
      'Crossover bearing costs 1,850. Ordered it.',
      seen: false,
    );
    return out..sort((a, b) => a.at.compareTo(b.at));
  }

  List<Notice> _notices() {
    final out = <Notice>[];
    void tell(
      String to,
      DateTime at,
      String title,
      String body,
      NoticeKind kind, [
      String? route,
      bool seen = false,
    ]) => out.add(
      Notice(
        id: _id('o'),
        to: to,
        at: at,
        title: title,
        body: body,
        kind: kind,
        route: route,
        seen: seen,
      ),
    );
    tell(
      Persona.member,
      _ago(95),
      'Meera sent a message',
      'Push day next. Try the bench with a pause.',
      NoticeKind.message,
      '/chat/${Persona.trainer}',
    );
    tell(
      Persona.member,
      _day(-2, 17, 20),
      'Ananya reviewed your week',
      'Four good protein days in a row.',
      NoticeKind.food,
      '/member/fuel',
    );
    tell(
      Persona.member,
      _day(-1, 19, 6),
      'New personal record',
      'Back squat, 97.5 kg for 6.',
      NoticeKind.win,
      '/member/you',
      true,
    );
    tell(
      Persona.member,
      _day(-7, 12),
      'Shower 2 is fixed',
      'Thanks for telling us.',
      NoticeKind.repair,
      null,
      true,
    );
    tell(
      Persona.trainer,
      _ago(240),
      'Sneha wants a session',
      'I want to learn the barbell squat.',
      NoticeKind.booking,
      '/trainer/today',
    );
    tell(
      Persona.trainer,
      _ago(50),
      'Samuel set a record',
      'Deadlift, 180 kg for 3.',
      NoticeKind.win,
      '/trainer/client/m_samuel',
    );
    tell(
      Persona.reception,
      _ago(35),
      'New sign-up',
      'Zoya Kapoor created an account.',
      NoticeKind.club,
      '/desk/leads',
    );
    tell(
      Persona.reception,
      _ago(160),
      'Treadmill 3 is out of order',
      'Ravi has been told.',
      NoticeKind.repair,
    );
    tell(
      Persona.nutritionist,
      _ago(130),
      'Geeta wants a consult',
      'More energy in the afternoon.',
      NoticeKind.booking,
      '/nutrition/today',
    );
    tell(
      Persona.technician,
      _ago(160),
      'Urgent: treadmill 3 stops by itself',
      'Reported by Priya.',
      NoticeKind.repair,
      '/tech/jobs',
    );
    tell(
      Persona.owner,
      _ago(160),
      'Treadmill 3 is out of order',
      'Reported by Priya.',
      NoticeKind.repair,
      '/owner/pulse',
    );
    tell(
      Persona.owner,
      _day(-1, 21),
      'Yesterday is counted',
      'Revenue and visits are in.',
      NoticeKind.payment,
      '/owner/money',
      true,
    );
    tell(
      Persona.guest,
      _ago(34),
      'Your first class is free',
      'Pick any class this week. No card needed.',
      NoticeKind.club,
      '/start/classes',
    );
    return out..sort((a, b) => b.at.compareTo(a.at));
  }

  List<Announcement> _announcements() => [
    Announcement(
      id: _id('z'),
      title: 'Sauna open until midnight',
      body: 'From this week the recovery zone stays open until midnight, every day.',
      audience: const [Role.guest, Role.member, Role.trainer, Role.reception],
      by: Persona.owner,
      at: _day(-1, 10),
      pinned: true,
    ),
    Announcement(
      id: _id('z'),
      title: 'Barbell meet on the last Saturday',
      body: 'Friendly in-house meet. Squat, bench, deadlift. Sign up at the front desk.',
      audience: const [Role.member, Role.trainer],
      by: 't_kabir',
      at: _day(-3, 9),
    ),
    Announcement(
      id: _id('z'),
      title: 'Team breakfast on Friday',
      body: '8 am in the café corner. I am buying.',
      audience: const [
        Role.trainer,
        Role.reception,
        Role.nutritionist,
        Role.technician,
      ],
      by: Persona.owner,
      at: _day(-2, 18),
    ),
  ];

  List<Review> _reviews() => [
    Review(
      id: _id('q'),
      by: 'm_priya',
      about: Persona.trainer,
      stars: 5,
      text: 'I deadlift now. Me. I still can\'t believe it.',
      at: _day(-4, 12),
    ),
    Review(
      id: _id('q'),
      by: 'm_samuel',
      about: Persona.trainer,
      stars: 5,
      text: 'Sees the one thing that is off and fixes it with three words.',
      at: _day(-9, 20),
    ),
    Review(
      id: _id('q'),
      by: 'm_rohan',
      about: Persona.trainer,
      stars: 4,
      text: 'Great sessions. Popular hours fill up fast.',
      at: _day(-15, 8),
    ),
    Review(
      id: _id('q'),
      by: 'm_grace',
      about: 't_kabir',
      stars: 5,
      text: 'My squat went from scared to solid.',
      at: _day(-6, 19),
    ),
    Review(
      id: _id('q'),
      by: 'm_pooja',
      about: 't_tara',
      stars: 5,
      text: 'My back stopped hurting after three weeks.',
      at: _day(-3, 9),
    ),
    Review(
      id: _id('q'),
      by: 'm_joel',
      about: 't_imran',
      stars: 5,
      text: 'Hardest hour of my week and I love it.',
      at: _day(-8, 21),
    ),
    Review(
      id: _id('q'),
      by: 'm_tanvi',
      about: 't_lina',
      stars: 4,
      text: 'The playlist alone is worth it.',
      at: _day(-11, 20),
    ),
    Review(
      id: _id('q'),
      by: 'm_divya',
      about: Persona.nutritionist,
      stars: 5,
      text: 'Kept my mother\'s cooking in the plan.',
      at: _day(-10, 13),
    ),
    Review(
      id: _id('q'),
      by: 'm_ritika',
      about: 'boxing',
      stars: 5,
      text: 'Left the office stress on the bag.',
      at: _day(-5, 21),
    ),
    Review(
      id: _id('q'),
      by: 'm_neha',
      about: 'strength_basics',
      stars: 5,
      text: 'Small group, real coaching.',
      at: _day(-6, 8),
    ),
    Review(
      id: _id('q'),
      by: 'm_kevin',
      about: 'club',
      stars: 5,
      text: 'Chalk allowed, mirrors clean, people kind.',
      at: _day(-2, 19),
    ),
    Review(
      id: _id('q'),
      by: 'm_amrita',
      about: 'club',
      stars: 4,
      text: 'Showers get crowded at 8.',
      at: _day(-7, 20),
    ),
  ];

  Map<String, Map<Award, DateTime>> _awards() => {
    Persona.member: {
      Award.firstRep: _day(-112, 19),
      Award.firstRecord: _day(-108, 19),
      Award.tenVisits: _day(-92, 19),
      Award.weekStreak: _day(-105, 19),
      Award.tonne: _day(-110, 19),
      Award.fourWeeks: _day(-64, 19),
      Award.tenRecords: _day(-58, 19),
      Award.fiftyVisits: _day(-9, 19),
      Award.bodyweight: _day(-31, 19),
    },
    for (final id in _meeraClients.skip(1))
      id: {Award.firstRep: _day(-38), Award.tenVisits: _day(-12)},
  };

  List<AuditEntry> _audit() => [
    AuditEntry(
      id: _id('y'),
      at: _ago(70),
      by: Persona.technician,
      text: 'Started work on locker 17',
      kind: AuditKind.building,
    ),
    AuditEntry(
      id: _id('y'),
      at: _ago(155),
      by: Persona.reception,
      text: 'Put treadmill 3 out of order',
      kind: AuditKind.building,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-1, 21, 52),
      by: 'r_nisha',
      text: 'Closed the till',
      kind: AuditKind.money,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-1, 16, 12),
      by: Persona.reception,
      text: 'Moved Ishaan Grover to Visited',
      kind: AuditKind.desk,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-1, 12, 5),
      by: Persona.trainer,
      text: 'Assigned Push, pull, legs to Rohan Das',
      kind: AuditKind.training,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-1, 10),
      by: Persona.owner,
      text: 'Sent "Sauna open until midnight" to 4 roles',
      kind: AuditKind.club,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-2, 15, 30),
      by: Persona.owner,
      text: 'Gave trainers access to training progress',
      kind: AuditKind.access,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-2, 11),
      by: Persona.nutritionist,
      text: 'Updated the meal plan of Priya Nair',
      kind: AuditKind.training,
    ),
    AuditEntry(
      id: _id('y'),
      at: _day(-3, 9, 20),
      by: Persona.owner,
      text: 'Changed Six months from 12,499 to 11,999',
      kind: AuditKind.money,
    ),
  ];
}
