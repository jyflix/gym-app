import 'dart:math' as math;

import '../core/format.dart';
import '../domain/domain.dart';
import 'exercises.dart';
import 'foods.dart';
import 'gym_state.dart';

/// Monday of the week [d] falls in.
DateTime weekOf(DateTime d) => DateTime(d.year, d.month, d.day - d.weekday + 1);

DateTime monthOf(DateTime d) => DateTime(d.year, d.month);

/// Key of one person's day in [GymState.water].
String dayKey(String personId, DateTime d) =>
    '$personId|${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

T? _find<T>(Iterable<T> items, bool Function(T) test) {
  for (final i in items) {
    if (test(i)) return i;
  }
  return null;
}

/// Questions about people and access.
extension PeopleQueries on GymState {
  Person? personOrNull(String? id) =>
      id == null ? null : _find(people, (p) => p.id == id);

  /// The person, or a stand-in when the account is gone.
  Person person(String id) =>
      personOrNull(id) ??
      Person(
        id: id,
        name: 'Former member',
        role: Role.member,
        look: const AvatarLook(),
        joined: DateTime(2020),
        active: false,
      );

  MemberProfile profileOf(String id) => profiles[id] ?? MemberProfile(id: id);

  List<Person> get members => [
    for (final p in people)
      if (p.role == Role.member && p.active) p,
  ];

  List<Person> get team => [
    for (final p in people)
      if (p.role.isStaff && p.active) p,
  ];

  List<Person> withRole(Role role) => [
    for (final p in people)
      if (p.role == role && p.active) p,
  ];

  /// Members this trainer or nutritionist looks after, by name.
  List<Person> clientsOf(String staffId) => [
    for (final p in members)
      if (profileOf(p.id).trainerId == staffId ||
          profileOf(p.id).nutritionistId == staffId)
        p,
  ]..sort((a, b) => a.name.compareTo(b.name));

  /// Who to ask about food: the member's own nutritionist, or else whoever works
  /// as one.
  Person? nutritionistOf(String memberId) {
    final team = withRole(Role.nutritionist);
    final id = profileOf(memberId).nutritionistId;
    return _find(team, (p) => p.id == id) ?? team.firstOrNull;
  }

  bool can(Role role, Permission p) => access[role]?.contains(p) ?? false;
}

/// What the bill for [a] says.
String billText(Appointment a) => '${a.kind.label}, ${Fmt.date(a.start)}';

/// Questions about plans and money.
extension MoneyQueries on GymState {
  Plan? planById(String? id) => _find(plans, (p) => p.id == id);
  Plan? planOf(String memberId) => planById(memberships[memberId]?.planId);

  MembershipState membershipState(String memberId) =>
      memberships[memberId]?.stateAt(now()) ?? MembershipState.none;

  /// Whether the plan is good for this time of day. At the gate people may be a
  /// little [early].
  bool planCovers(
    String memberId,
    DateTime at, {
    Duration early = Duration.zero,
  }) {
    final plan = memberships[memberId]?.planId;
    return _isGoodAt(plan, at) || _isGoodAt(plan, at.add(early));
  }

  /// Off-peak is for weekdays from 10 am to 4 pm, every other plan is good around
  /// the clock.
  static bool _isGoodAt(String? planId, DateTime t) =>
      planId != 'offpeak' || t.weekday <= 5 && t.hour >= 10 && t.hour < 16;

  /// Classes [memberId] has booked that are outside the hours of another plan.
  List<ClassSession> lostWith(String planId, String memberId) => [
    for (final s in bookingsOf(memberId))
      if (s.isOpenAt(now()) && !_isGoodAt(planId, s.start)) s,
  ];

  /// When the next break ends, if anyone is on one.
  DateTime? get nextReturn {
    final t = now();
    DateTime? next;
    for (final m in memberships.values) {
      final end = m.frozenUntil;
      if (end == null || !end.isAfter(t)) continue;
      if (next == null || end.isBefore(next)) next = end;
    }
    return next;
  }

  List<Invoice> openInvoices([String? memberId]) => [
    for (final i in invoices)
      if (i.isOpen && (memberId == null || i.memberId == memberId)) i,
  ]..sort((a, b) => a.due.compareTo(b.due));

  int owedBy(String memberId) =>
      openInvoices(memberId).fold(0, (s, i) => s + i.amount);

  /// The bill for a session without a prepaid one, paid or not. Null when there
  /// was none.
  Invoice? billFor(Appointment a) {
    final bills = invoices.where(
      (i) =>
          i.memberId == a.memberId &&
          i.reason == billText(a) &&
          i.due.isAtSameMomentAs(a.start),
    );
    return bills.where((i) => i.isOpen).firstOrNull ?? bills.lastOrNull;
  }

  /// What was paid for the bill of a session and not refunded since.
  Payment? paidFor(Appointment a) => payments
      .where(
        (p) =>
            !p.refunded &&
            p.personId == a.memberId &&
            p.lines.any((l) => l.name == billText(a)),
      )
      .firstOrNull;

  List<Payment> paymentsOf(String personId) => [
    for (final p in payments)
      if (p.personId == personId) p,
  ];

  Promo? promo(String code) =>
      _find(promos, (p) => p.id == code.trim().toUpperCase());

  /// Revenue from [from] up to, but not including, [to].
  int revenue(DateTime from, DateTime to, {PayKind? kind}) => payments.fold(
    0,
    (s, p) =>
        s +
        (!p.at.isBefore(from) &&
                p.at.isBefore(to) &&
                (kind == null || p.kind == kind)
            ? p.net
            : 0),
  );

  Map<PayKind, int> revenueByKind(DateTime from, DateTime to) => {
    for (final k in PayKind.values) k: revenue(from, to, kind: k),
  };

  /// Revenue for each of the last [days] days, oldest first.
  List<int> dailyRevenue(int days) {
    final today = dayOf(now());
    return [
      for (var i = days - 1; i >= 0; i--)
        revenue(
          DateTime(today.year, today.month, today.day - i),
          DateTime(today.year, today.month, today.day - i + 1),
        ),
    ];
  }

  int spent(DateTime from, DateTime to) => expenses.fold(
    0,
    (s, e) => s + (!e.on.isBefore(from) && e.on.isBefore(to) ? e.amount : 0),
  );

  /// Closed months followed by the month we are in, oldest first.
  List<MonthFigures> get allMonths {
    final t = now();
    final start = monthOf(t);
    final end = DateTime(t.year, t.month + 1);
    final joinedNow = people
        .where((p) => p.role == Role.member && !p.joined.isBefore(start))
        .length;
    return [
      ...months,
      MonthFigures(
        month: start,
        revenue: revenueByKind(start, end),
        expenses: spent(start, end),
        members: activeMemberCount,
        joined: joinedNow,
        left: memberships.values
            .where(
              (m) =>
                  m.frozenSince == null &&
                  m.end.isAfter(start) &&
                  m.end.isBefore(t),
            )
            .length,
      ),
    ];
  }

  int get activeMemberCount => members
      .where(
        (p) => switch (membershipState(p.id)) {
          MembershipState.active ||
          MembershipState.endingSoon ||
          MembershipState.frozen => true,
          _ => false,
        },
      )
      .length;

  /// Members whose plan ends within [days] days, soonest first.
  List<Person> endingWithin(int days) {
    final t = now();
    final out = [
      for (final p in members)
        if (memberships[p.id] case final m?
            when !m.end.isBefore(t) && m.end.difference(t).inDays < days)
          p,
    ];
    return out..sort(
      (a, b) => memberships[a.id]!.end.compareTo(memberships[b.id]!.end),
    );
  }

  Product? product(String id) => _find(products, (p) => p.id == id);
  List<Product> get lowStock => [
    for (final p in products)
      if (p.isLow) p,
  ];
}

/// How full a place is, in words.
enum Busyness {
  quiet('Quiet'),
  steady('Steady'),
  busy('Busy'),
  packed('Packed');

  const Busyness(this.label);

  final String label;

  static Busyness of(double share) => switch (share) {
    < .3 => quiet,
    < .55 => steady,
    < .8 => busy,
    _ => packed,
  };
}

/// Questions about who is in the building.
extension VisitQueries on GymState {
  List<Visit> get inside => [
    for (final v in visits)
      if (v.isInside) v,
  ];

  int get insideCount => visits.where((v) => v.isInside).length;

  Visit? openVisit(String personId) =>
      _find(visits, (v) => v.isInside && v.personId == personId);

  bool isInside(String personId) => openVisit(personId) != null;

  /// Share of the comfortable capacity in use, 0 to 1 and sometimes above.
  double get fullness => info.capacity == 0 ? 0 : insideCount / info.capacity;

  Busyness get busyness => Busyness.of(fullness);

  Map<Zone, int> get zoneCounts {
    final out = {for (final z in Zone.values) z: 0};
    for (final v in visits) {
      if (v.isInside) out[v.zone] = out[v.zone]! + 1;
    }
    return out;
  }

  List<Visit> visitsOf(String personId) => [
    for (final v in visits)
      if (v.personId == personId) v,
  ];

  List<Visit> visitsOn(DateTime day) => [
    for (final v in visits)
      if (sameDay(v.inAt, day)) v,
  ];

  DateTime? lastVisit(String personId) =>
      _find(visits, (v) => v.personId == personId)?.inAt;

  /// Days with a visit in the week of [day].
  Set<int> weekdaysVisited(String personId, DateTime day) {
    final from = weekOf(day);
    final to = DateTime(from.year, from.month, from.day + 7);
    return {
      for (final v in visits)
        if (v.personId == personId &&
            !v.inAt.isBefore(from) &&
            v.inAt.isBefore(to))
          v.inAt.weekday,
    };
  }

  /// Weeks in a row in which the person reached their weekly goal. The running
  /// week only counts once the goal is met, and never breaks the streak.
  int weekStreak(String personId) {
    final goal = profileOf(personId).weeklyGoal;
    final byWeek = <DateTime, Set<int>>{};
    for (final v in visits) {
      if (v.personId == personId) {
        (byWeek[weekOf(v.inAt)] ??= {}).add(v.inAt.weekday);
      }
    }
    var week = weekOf(now());
    var streak = (byWeek[week]?.length ?? 0) >= goal ? 1 : 0;
    while (true) {
      week = DateTime(week.year, week.month, week.day - 7);
      if ((byWeek[week]?.length ?? 0) < goal) return streak;
      streak++;
    }
  }

  /// Members who used to come and have gone quiet for [days] days or more,
  /// longest absence first. Worth a phone call.
  List<Person> goneQuiet({int days = 12}) {
    final t = now();
    final out = <(Person, DateTime)>[
      for (final p in members)
        if (membershipState(p.id).canEnter)
          if (lastVisit(p.id) case final last?
              when t.difference(last).inDays >= days)
            (p, last),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final (p, _) in out) p];
  }

  /// How many people are usually inside at each hour of each weekday (Monday
  /// first), from past days.
  List<List<double>> get typicalWeek {
    final sums = List.generate(7, (_) => List.filled(24, 0.0));
    final days = List.filled(7, 0);
    for (final d in traffic) {
      final w = d.day.weekday - 1;
      days[w]++;
      for (var h = 0; h < 24; h++) {
        sums[w][h] += d.hours[h];
      }
    }
    return [
      for (var w = 0; w < 7; w++)
        [for (final v in sums[w]) days[w] == 0 ? 0 : v / days[w]],
    ];
  }

  Locker? lockerOf(String memberId) =>
      _find(lockers, (l) => l.memberId == memberId);
}

/// Questions about the timetable and appointments.
extension ScheduleQueries on GymState {
  ClassType classType(String id) =>
      _find(classTypes, (c) => c.id == id) ?? classTypes.first;

  ClassSession? session(String? id) => _find(sessions, (s) => s.id == id);

  /// Classes on one day, by time. Cancelled ones are left out unless asked for.
  List<ClassSession> sessionsOn(DateTime day, {bool cancelled = false}) => [
    for (final s in sessions)
      if (sameDay(s.start, day) && (cancelled || !s.isCancelled)) s,
  ];

  /// What this member has booked from now on, by time.
  List<ClassSession> bookingsOf(String memberId) => [
    for (final s in sessions)
      if (!s.isCancelled &&
          s.end.isAfter(now()) &&
          (s.booked.contains(memberId) || s.waitlist.contains(memberId)))
        s,
  ];

  List<ClassSession> sessionsBy(String trainerId, DateTime day) => [
    for (final s in sessionsOn(day))
      if (s.trainerId == trainerId) s,
  ];

  Appointment? appointment(String id) => _find(appointments, (a) => a.id == id);

  /// Every appointment of a member of staff, by time.
  List<Appointment> appointmentsOf(String staffId, {DateTime? on}) => [
    for (final a in appointments)
      if (a.staffId == staffId && (on == null || sameDay(a.start, on))) a,
  ];

  List<Appointment> appointmentsFor(String memberId) => [
    for (final a in appointments)
      if (a.memberId == memberId) a,
  ];

  /// Start times on [day] when this member of staff is free for [minutes].
  List<DateTime> freeTimes(String staffId, DateTime day, {int minutes = 60}) {
    final work = staff[staffId];
    if (work == null || work.daysOff.contains(day.weekday)) return const [];
    final busy = [
      for (final s in sessionsBy(staffId, day)) (s.start, s.end),
      for (final a in appointmentsOf(staffId, on: day))
        if (a.isOpen) (a.start, a.end),
    ];
    final earliest = now().add(const Duration(minutes: 30));
    return [
      for (var m = work.startMinute; m + minutes <= work.endMinute; m += 60)
        if (DateTime(day.year, day.month, day.day, m ~/ 60, m % 60) case final t
            when t.isAfter(earliest) &&
                !busy.any(
                  (b) =>
                      t.isBefore(b.$2) &&
                      t.add(Duration(minutes: minutes)).isAfter(b.$1),
                ))
          t,
    ];
  }
}

/// A member's best set of an exercise and when it happened.
typedef Record = ({LoggedSet set, DateTime at});

/// Questions about training.
extension TrainingQueries on GymState {
  Program? program(String? id) => _find(programs, (p) => p.id == id);

  Program? programOf(String memberId) =>
      program(assignments[memberId]?.programId);

  /// The workout that is up next, or null without a programme.
  ({Program program, int index, int week, ProgramDay day})? nextWorkout(
    String memberId,
  ) {
    final a = assignments[memberId];
    final p = program(a?.programId);
    if (a == null || p == null || p.days.isEmpty) return null;
    final index = a.done % p.days.length;
    return (
      program: p,
      index: index,
      week: math.min(a.done ~/ p.days.length + 1, p.weeks),
      day: p.days[index],
    );
  }

  /// Programmes this member can pick from: public ones and their own.
  List<Program> programsFor(String memberId) => [
    for (final p in programs)
      if (p.forMember == null || p.forMember == memberId) p,
  ];

  /// Newest first.
  List<WorkoutLog> workoutsOf(String memberId) => [
    for (final w in workouts)
      if (w.memberId == memberId) w,
  ];

  /// Best set per exercise by estimated one-rep max (or most reps, or longest
  /// time when there is no weight).
  Map<String, Record> recordsOf(String memberId) {
    final best = <String, Record>{};
    for (final w in workoutsOf(memberId).reversed) {
      for (final s in w.sets) {
        final b = best[s.exerciseId]?.set;
        if (b == null || beats(s, b)) {
          best[s.exerciseId] = (set: s, at: w.start);
        }
      }
    }
    return best;
  }

  /// Sets of [exerciseId] from the last workout that had it.
  List<LoggedSet> lastSets(String memberId, String exerciseId) {
    for (final w in workouts) {
      if (w.memberId != memberId) continue;
      final sets = [
        for (final s in w.sets)
          if (s.exerciseId == exerciseId) s,
      ];
      if (sets.isNotEmpty) return sets;
    }
    return const [];
  }

  /// Best estimated one-rep max per workout, oldest first, for a trend line.
  List<(DateTime, double)> strengthTrend(String memberId, String exerciseId) =>
      [
        for (final w in workoutsOf(memberId).reversed)
          if ([
                for (final s in w.sets)
                  if (s.exerciseId == exerciseId) s.oneRepMax,
              ]
              case final all when all.isNotEmpty)
            (w.start, all.reduce(math.max)),
      ];

  /// How much each muscle worked in the last [days] days, 0 to 1. Twelve hard
  /// sets a week fill a muscle up.
  Map<Muscle, double> muscleHeat(String memberId, {int days = 7}) {
    final from = now().subtract(Duration(days: days));
    final sets = <Muscle, double>{};
    for (final w in workouts) {
      if (w.memberId != memberId || w.start.isBefore(from)) continue;
      for (final s in w.sets) {
        final e = exerciseById(s.exerciseId);
        for (final m in e.primary) {
          sets[m] = (sets[m] ?? 0) + 1;
        }
        for (final m in e.secondary) {
          sets[m] = (sets[m] ?? 0) + .5;
        }
      }
    }
    final full = 12 * days / 7;
    return {for (final e in sets.entries) e.key: math.min(1, e.value / full)};
  }

  /// Oldest first.
  List<BodyEntry> bodyOf(String memberId) => [
    for (final b in body)
      if (b.memberId == memberId) b,
  ];

  double? weightOf(String memberId) => bodyOf(memberId).lastOrNull?.kg;

  /// Total kilos lifted in the week of [day].
  double weekVolume(String memberId, DateTime day) {
    final from = weekOf(day);
    final to = DateTime(from.year, from.month, from.day + 7);
    return workouts.fold(
      0,
      (s, w) =>
          s +
          (w.memberId == memberId &&
                  !w.start.isBefore(from) &&
                  w.start.isBefore(to)
              ? w.volume
              : 0),
    );
  }
}

/// Whether [a] is a better set than [b] of the same exercise.
bool beats(LoggedSet a, LoggedSet b) =>
    a.kg == 0 && b.kg == 0 ? a.reps > b.reps : a.oneRepMax > b.oneRepMax + .01;

/// Level from experience points. Each level takes a bit longer than the last.
({int level, double progress, int toNext}) levelOf(int xp) {
  var level = 1;
  var need = 200;
  var left = xp;
  while (left >= need) {
    left -= need;
    level++;
    need = 200 + (level - 1) * 60;
  }
  return (level: level, progress: left / need, toNext: need - left);
}

/// Questions about food.
extension FoodQueries on GymState {
  /// By time.
  List<MealEntry> mealsOn(String memberId, DateTime day) => [
    for (final m in meals.reversed)
      if (m.memberId == memberId && sameDay(m.at, day)) m,
  ];

  Macros eatenOn(String memberId, DateTime day) => [
    for (final m in mealsOn(memberId, day)) foodById(m.foodId).macros * m.qty,
  ].fold(const Macros(), (a, b) => a + b);

  int waterOn(String memberId, DateTime day) =>
      water[dayKey(memberId, day)] ?? 0;

  /// The member's meal plan, or targets worked out from their goal.
  DietPlan dietOf(String memberId) => diets[memberId] ?? suggestDiet(memberId);

  /// Mifflin-St Jeor at a light activity level, averaged over sexes, shifted by
  /// goal. A starting point until the nutritionist writes a real plan.
  DietPlan suggestDiet(String memberId) {
    final p = profileOf(memberId);
    final kg = weightOf(memberId) ?? p.targetKg;
    final age = now().year - p.birthYear;
    final rest = 10 * kg + 6.25 * p.heightCm - 5 * age - 78;
    final shift = switch (p.goal) {
      Goal.leaner => -400,
      Goal.muscle => 300,
      Goal.stronger => 150,
      _ => 0,
    };
    final kcal =
        ((rest * (1.3 + p.weeklyGoal * .06) + shift) / 10).round() * 10.0;
    final protein = (kg * (p.goal == Goal.mobile ? 1.3 : 1.8)).roundToDouble();
    final fat = (kcal * .27 / 9).roundToDouble();
    return DietPlan(
      memberId: memberId,
      target: Macros(
        kcal: kcal,
        protein: protein,
        fat: fat,
        carbs: math.max(
          60,
          ((kcal - protein * 4 - fat * 9) / 4).roundToDouble(),
        ),
      ),
      waterMl: ((kg * 35) / 250).round() * 250,
      updated: now(),
    );
  }

  List<DietNote> dietNotesFor(String memberId) => [
    for (final n in dietNotes)
      if (n.memberId == memberId) n,
  ];
}

/// Questions about the building.
extension BuildingQueries on GymState {
  Machine? machine(String? id) => _find(machines, (m) => m.id == id);
  Ticket? ticket(String id) => _find(tickets, (t) => t.id == id);

  /// Most urgent first, then oldest.
  List<Ticket> get openTickets =>
      [
        for (final t in tickets)
          if (t.isOpen) t,
      ]..sort((a, b) {
        final p = b.priority.index.compareTo(a.priority.index);
        return p != 0 ? p : a.opened.compareTo(b.opened);
      });

  List<Ticket> ticketsOf(String machineId) => [
    for (final t in tickets)
      if (t.machineId == machineId) t,
  ];

  /// Open problems per zone, for markers on the floor map.
  Map<Zone, int> get alerts {
    final out = <Zone, int>{};
    for (final t in tickets) {
      if (t.isOpen) out[t.zone] = (out[t.zone] ?? 0) + 1;
    }
    return out;
  }

  /// Share of machines that work, 0 to 1.
  double get uptime => machines.isEmpty
      ? 1
      : machines.where((m) => m.status != MachineStatus.down).length /
            machines.length;
}

/// Questions about messages, notices and the community.
extension SocialQueries on GymState {
  /// Newest first.
  List<Notice> noticesFor(String personId) => [
    for (final n in notices)
      if (n.to == personId) n,
  ];

  int unreadNotices(String personId) =>
      notices.where((n) => n.to == personId && !n.seen).length;

  /// Messages between two people, oldest first.
  List<Message> thread(String a, String b) => [
    for (final m in messages)
      if (m.between(a, b)) m,
  ];

  /// Conversations of a person, most recent first.
  List<({Person other, Message last, int unread})> threadsOf(String me) {
    final last = <String, Message>{};
    final unread = <String, int>{};
    for (final m in messages) {
      if (m.from != me && m.to != me) continue;
      final o = m.other(me);
      last[o] = m;
      if (m.to == me && !m.seen) unread[o] = (unread[o] ?? 0) + 1;
    }
    final out = [
      for (final e in last.entries)
        (other: person(e.key), last: e.value, unread: unread[e.key] ?? 0),
    ];
    return out..sort((a, b) => b.last.at.compareTo(a.last.at));
  }

  int unreadMessages(String me) =>
      messages.where((m) => m.to == me && !m.seen).length;

  /// Pinned first, then newest.
  List<Announcement> announcementsFor(Role role) =>
      [
        for (final a in announcements)
          if (a.audience.contains(role)) a,
      ]..sort((a, b) {
        if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
        return b.at.compareTo(a.at);
      });

  /// What a member has done for a metric between two moments.
  int metricFor(
    String memberId,
    ChallengeMetric metric,
    DateTime from,
    DateTime to,
  ) {
    bool within(DateTime t) => !t.isBefore(from) && t.isBefore(to);
    return switch (metric) {
      ChallengeMetric.visits => {
        for (final v in visits)
          if (v.personId == memberId && within(v.inAt)) dayOf(v.inAt),
      }.length,
      ChallengeMetric.volume =>
        workouts
            .where((w) => w.memberId == memberId && within(w.start))
            .fold(0.0, (s, w) => s + w.volume)
            .round(),
      ChallengeMetric.minutes =>
        workouts
            .where((w) => w.memberId == memberId && within(w.start))
            .fold(0, (s, w) => s + w.minutes),
      ChallengeMetric.classes =>
        sessions
            .where((s) => s.attended.contains(memberId) && within(s.start))
            .length,
    };
  }

  int challengeProgress(Challenge c, String memberId) =>
      metricFor(memberId, c.metric, c.start, c.end);

  /// Everyone in a challenge, best first.
  List<({Person person, int score})> standings(Challenge c) => [
    for (final id in c.joined)
      (person: person(id), score: challengeProgress(c, id)),
  ]..sort((a, b) => b.score.compareTo(a.score));

  /// Members ranked by a metric this month, best first. Zero scores are left
  /// out.
  List<({Person person, int score})> ranking(ChallengeMetric metric) {
    final t = now();
    final from = monthOf(t);
    return [
      for (final p in members)
        if (metricFor(p.id, metric, from, t) case final score when score > 0)
          (person: p, score: score),
    ]..sort((a, b) => b.score.compareTo(a.score));
  }

  List<Review> reviewsOf(String about) => [
    for (final r in reviews)
      if (r.about == about) r,
  ];
}

/// Whether two numbers are the same, with or without spaces and the code of the
/// country.
bool _samePhone(String a, String b) {
  String digits(String s) =>
      s.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0+'), '');
  final (x, y) = (digits(a), digits(b));
  final shorter = x.length < y.length ? x : y;
  return shorter.length >= 7 && x.endsWith(shorter) && y.endsWith(shorter);
}

/// Questions about people who might join.
extension DeskQueries on GymState {
  Lead? lead(String id) => _find(leads, (l) => l.id == id);

  Lead? leadOf(String personId) => _find(leads, (l) => l.personId == personId);

  /// Someone the club knows by this number who has no account yet.
  Lead? leadByPhone(String phone) => _find(
    leads,
    (l) => l.personId == null && l.stage.isOpen && _samePhone(l.phone, phone),
  );

  /// Whether a new user has used the free first visit: they came through the
  /// gate, or a coach saw them in their class.
  bool hadFreeVisit(String personId) {
    final lead = leadOf(personId);
    return lead?.stage == LeadStage.visited ||
        (session(lead?.sessionId)?.attended.contains(personId) ?? false);
  }

  /// Friends [memberId] brings along on a guest pass, soonest first. Yesterday's
  /// are left out.
  List<Lead> guestsOf(String memberId) {
    final today = dayOf(now());
    return [
      for (final l in leads)
        if (l.invitedBy == memberId &&
            l.onPass &&
            l.stage == LeadStage.trial &&
            !(l.trialAt?.isBefore(today) ?? true))
          l,
    ]..sort((a, b) => a.trialAt!.compareTo(b.trialAt!));
  }

  List<Lead> leadsIn(LeadStage stage) => [
    for (final l in leads)
      if (l.stage == stage) l,
  ];

  /// First visits planned for [day], by time. Nobody comes for a class that was
  /// called off.
  List<Lead> trialsOn(DateTime day) => [
    for (final l in leads)
      if (l.trialAt != null &&
          sameDay(l.trialAt!, day) &&
          l.stage == LeadStage.trial &&
          !_isOff(l))
        l,
  ]..sort((a, b) => a.trialAt!.compareTo(b.trialAt!));

  /// A tour that was planned later takes the place of the class.
  bool _isOff(Lead lead) => switch (session(lead.sessionId)) {
    final s? => s.isCancelled && s.start == lead.trialAt,
    null => false,
  };

  /// Share of finished leads that joined, 0 to 1.
  double get conversion {
    final closed = leads.where((l) => !l.stage.isOpen).length;
    if (closed == 0) return 0;
    return leads.where((l) => l.stage == LeadStage.joined).length / closed;
  }
}
