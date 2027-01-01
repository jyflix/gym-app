import 'dart:convert';
import 'dart:math';

import 'package:clock/clock.dart' show Clock, withClock;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knurl/core/format.dart';
import 'package:knurl/data/boot.dart';
import 'package:knurl/data/data.dart';
import 'package:knurl/data/gym_state.dart';
import 'package:knurl/data/seed/seed.dart';
import 'package:knurl/data/vault.dart';

/// A long run: `flutter test test/data/fuzz_test.dart --dart-define=STEPS=5000
/// --dart-define=CLUBS=8`.
const _steps = int.fromEnvironment('STEPS', defaultValue: 260);
const _clubs = int.fromEnvironment('CLUBS', defaultValue: 1);

/// A club where anybody does anything, for weeks.
class Chaos {
  Chaos(int seed) : _rng = Random(seed);

  final Random _rng;
  DateTime t = DateTime(2027, 3, 24, 17, 20);

  late final ProviderContainer _c;

  GymState get gym => _c.read(gymProvider);
  GymStore get store => _c.read(gymProvider.notifier);

  /// What happened last, for when something is wrong.
  final trail = <String>[];
  final refused = <String>{};
  int worked = 0;

  Future<void> run(int steps) => withClock(Clock(() => t), () async {
    final boot = Boot(
      gym: _small(seedGym(t)),
      session: const Session(),
      vault: MemoryVault(),
    );
    _c = ProviderContainer(overrides: [bootProvider.overrideWithValue(boot)]);
    addTearDown(_c.dispose);
    for (var i = 0; i < steps; i++) {
      _pass();
      _act();
      final wrong = [...troubles(gym, t), if (i % 90 == 89) ?_lostInSaving()];
      if (wrong.isNotEmpty) {
        fail(
          '${wrong.take(5).join('\n')}\nafter\n${trail.reversed.take(12).join('\n')}',
        );
      }
    }
  });

  /// Every class is full, and the next ones only have room for a few.
  GymState _small(GymState g) => g.copyWith(
    sessions: [
      for (final s in g.sessions) s.copyWith(capacity: s.booked.length),
    ],
    classTypes: [
      for (final c in g.classTypes)
        ClassType.fromJson({...c.toJson(), 'capacity': 3}),
    ],
  );

  /// Time goes by. Now and then the app is closed for days.
  void _pass() {
    final minutes = switch (_rng.nextInt(200)) {
      0 => 60 * 24 * (1 + _rng.nextInt(20)),
      < 12 => 60 * (1 + _rng.nextInt(14)),
      < 70 => 1 + _rng.nextInt(50),
      _ => 0,
    };
    t = t.add(Duration(minutes: minutes, seconds: 1));
    if (minutes == 0) return;
    trail.add('-- ${Fmt.dayTime(t)}');
    store.catchUp();
  }

  void _act() {
    final who = _someone();
    _c.read(sessionProvider.notifier).enter(who.id);
    final (name, act) = _pick(_acts);
    try {
      act();
      worked++;
      trail.add('${who.id} $name');
    } on GymRule catch (rule) {
      refused.add(rule.message);
      trail.add('${who.id} $name: $rule');
    }
  }

  // Picking -------------------------------------------------------------------

  T _pick<T>(List<T> from) => from[_rng.nextInt(from.length)];
  bool get _maybe => _rng.nextBool();
  int _upTo(int n) => _rng.nextInt(n + 1);

  /// A few people meet again and again, so that they get in each other's way.
  Person _someone() => switch (_rng.nextInt(10)) {
    < 3 => gym.person(Persona.owner),
    < 5 => gym.person(Persona.reception),
    5 => _pick(gym.team),
    < 9 => gym.person(_few),
    _ => _pick(gym.people),
  };

  String get _few {
    final guests = gym.withRole(Role.guest);
    return guests.isNotEmpty && _maybe
        ? _pick(guests).id
        : gym.members[_rng.nextInt(8)].id;
  }

  /// A class of the next days. For [who] it is one that gets in the way of
  /// something, more often than not.
  String _class([String? who]) {
    final soon = [
      for (final s in gym.sessions)
        if (s.start.isAfter(t.subtract(const Duration(hours: 2))) &&
            s.start.isBefore(t.add(const Duration(days: 4))))
          s,
    ];
    final ahead = soon.isEmpty ? gym.sessions : soon;
    final taken = who == null || _rng.nextInt(3) == 0
        ? const <(DateTime, DateTime)>[]
        : [
            for (final s in gym.bookingsOf(who)) (s.start, s.end),
            for (final a in gym.appointmentsFor(who))
              if (a.isOpen) (a.start, a.end),
          ];
    final rivals = [
      for (final s in ahead)
        if (!s.booked.contains(who) &&
            !s.waitlist.contains(who) &&
            taken.any((b) => s.start.isBefore(b.$2) && s.end.isAfter(b.$1)))
          s,
    ];
    return _pick(rivals.isEmpty ? ahead : rivals).id;
  }

  /// A class [who] is on or waits for.
  String _classOf(String who) =>
      ([...gym.bookingsOf(who)]..shuffle(_rng)).firstOrNull?.id ?? _class();

  DateTime get _ahead => t.add(Duration(minutes: _upTo(60 * 24 * 6)));
  PayMethod get _pay => _pick(PayMethod.values);
  Plan get _plan => _pick(gym.plans);

  /// For the person at the phone, or for someone else.
  String? _for(String id) => _maybe ? id : null;
  String get _me => store.meId!;

  // Doing ---------------------------------------------------------------------

  late final List<(String, void Function())> _acts = [
    for (var i = 0; i < 5; i++) ('books a class', _book),
    for (var i = 0; i < 3; i++) ('gives a spot back', _giveBack),
    ('takes attendance', _attend),
    ('calls a class off', () => store.cancelClass(_class(), 'Ill.')),
    ('swaps a coach', _swapCoach),
    ('changes the timetable', _changeSlot),
    for (var i = 0; i < 3; i++) ('plans a session', _planSession),
    ('answers a session', _answer),
    ('ends a session', _endSession),
    for (var i = 0; i < 3; i++) ('goes through the gate', _gate),
    ('moves a locker', _locker),
    ('buys a plan', _buy),
    ('buys sessions', _buySessions),
    ('changes a plan', _changePlan),
    ('pays a bill', _payBill),
    ('sells', _sell),
    ('refunds', () => store.refund(_pick(gym.payments.take(40).toList()).id)),
    ('signs up', _signUp),
    ('plans a visit', _visit),
    ('works on leads', _leads),
    ('brings a friend', _friend),
    ('does repairs', _repair),
    ('keeps the books', _books),
    ('runs the club', _runClub),
    ('trains', _train),
    ('eats', _eat),
    ('talks', _talk),
    ('lives', () => store.liveBeat(_rng)),
  ];

  void _book() {
    final who = _for(_few);
    final id = _class(who ?? _me);
    final result = store.bookClass(id, memberId: who);
    // Whoever waits often has something else on by the time a spot opens up.
    if (result == BookingResult.waitlisted) _meanwhile(gym.session(id)!, who);
  }

  void _meanwhile(ClassSession s, String? who) {
    final coach = _pick(gym.withRole(Role.trainer)).id;
    final clash = gym
        .freeTimes(coach, s.start)
        .where(
          (f) =>
              f.isBefore(s.end) &&
              f.add(const Duration(hours: 1)).isAfter(s.start),
        )
        .firstOrNull;
    if (clash == null) return;
    store.planAppointment(staffId: coach, memberId: who, start: clash);
  }

  void _giveBack() {
    final lines = [
      for (final s in gym.sessions)
        if (s.isOpenAt(t) && s.booked.isNotEmpty && s.waitlist.isNotEmpty) s,
    ];
    if (lines.isNotEmpty && gym.person(_me).role.isStaff) {
      final s = _pick(lines);
      return store.cancelBooking(s.id, memberId: _pick(s.booked));
    }
    final who = _for(_few);
    store.cancelBooking(_classOf(who ?? _me), memberId: who);
  }

  void _attend() {
    final now = gym.sessions.where((s) => s.isOnAt(t)).toList();
    final s = gym.session(now.isEmpty ? _class() : _pick(now).id)!;
    if (_maybe) store.startClass(s.id);
    for (final id in s.booked.take(3)) {
      store.markAttendance(s.id, id, present: _rng.nextInt(4) > 0);
    }
    if (_maybe) store.finishClass(s.id);
  }

  void _swapCoach() =>
      store.swapTrainer(_class(), _pick(gym.withRole(Role.trainer)).id);

  void _changeSlot() {
    final old = _pick(gym.slots);
    if (_rng.nextInt(6) == 0 && gym.slots.length > 20) {
      return store.removeSlot(old.id);
    }
    store.saveSlot(
      ClassSlot(
        id: _rng.nextInt(5) == 0 ? store.newId('slot') : old.id,
        typeId: old.typeId,
        trainerId: _pick(gym.withRole(Role.trainer)).id,
        weekday: _maybe ? old.weekday : 1 + _rng.nextInt(7),
        minute: _maybe ? old.minute : 360 + 30 * _rng.nextInt(28),
      ),
    );
  }

  void _planSession() {
    final coach = _maybe ? Persona.trainer : _pick(gym.team).id;
    final day = t.add(Duration(days: _upTo(3)));
    final free = gym.freeTimes(coach, day);
    if (free.isEmpty) return;
    store.planAppointment(
      staffId: coach,
      memberId: gym.person(_me).role.isStaff ? _few : null,
      start: _pick(free),
      kind: _pick(AppointmentKind.values),
    );
  }

  Appointment get _session => _pick(
    gym.appointments.where((a) => a.isOpen).toList().isEmpty
        ? gym.appointments
        : gym.appointments.where((a) => a.isOpen).toList(),
  );

  void _answer() => store.answerAppointment(_session.id, accept: _maybe);

  void _endSession() {
    final a = _session;
    _maybe
        ? store.cancelAppointment(a.id, memberId: _for(a.memberId))
        : store.finishAppointment(a.id, missed: _maybe);
  }

  void _gate() {
    final who = _for(_few) ?? _me;
    if (!gym.isInside(who)) {
      final visit = store.checkIn(who);
      if (_rng.nextInt(4) == 0) store.undoCheckIn(visit.id);
      return;
    }
    final visit = gym.openVisit(who)!;
    store.checkOut(who);
    if (_rng.nextInt(4) == 0) store.undoCheckOut(visit.id);
  }

  void _locker() {
    final n = 1 + _rng.nextInt(gym.lockers.length);
    switch (_rng.nextInt(4)) {
      case 0:
        store.assignLocker(n, _few);
      case 1:
        store.releaseLocker(n);
      case 2:
        store.setLockerBroken(n, broken: true);
      default:
        store.setLockerBroken(n, broken: false);
    }
  }

  void _buy() => store.buyPlan(
    _plan.id,
    _pay,
    memberId: _for(_few),
    code: _maybe ? null : _pick(gym.promos).id,
  );

  void _buySessions() => store.buyTraining(
    _pick(gym.team).id,
    _upTo(12),
    _pay,
    memberId: _for(_few),
  );

  void _changePlan() {
    final who = _for(_few);
    switch (_rng.nextInt(4)) {
      case 0:
        store.pausePlan(_upTo(20), memberId: who);
      case 1:
        store.resumePlan(memberId: who);
      case 2:
        store.cancelPlan(memberId: who);
      default:
        store.setAutoRenew(on: _maybe, memberId: who);
    }
  }

  void _payBill() {
    final open = gym.openInvoices();
    if (open.isNotEmpty) store.payInvoice(_pick(open).id, _pay);
  }

  void _sell() {
    if (_rng.nextInt(4) == 0) {
      store.sellDayPass(name: 'Ola Nord', phone: '', method: _pay);
      return;
    }
    store.sell(
      {for (var i = 0; i < 3; i++) _pick(gym.products).id: _upTo(9)},
      _pay,
      personId: _for(_few),
    );
  }

  void _signUp() {
    final lead = _pick(gym.leads);
    if (_maybe) {
      store.register(name: 'Ida Berg', phone: lead.phone);
      return;
    }
    store.registerMember(
      name: 'Ida Berg',
      phone: '+91 55500 ${10000 + _rng.nextInt(90000)}',
      planId: _plan.id,
      method: _pay,
      leadId: _maybe && lead.stage.isOpen ? lead.id : null,
    );
  }

  void _visit() =>
      _rng.nextInt(3) == 0 ? store.cancelVisit() : store.requestVisit(_ahead);

  void _leads() {
    final lead = _pick(gym.leads);
    switch (_rng.nextInt(3)) {
      case 0:
        store.addLead(name: 'Uma Rao', phone: '');
      case 1 when lead.stage.isOpen:
        store.planTrial(lead.id, _ahead);
      case _ when lead.stage.isOpen:
        store.moveLead(lead.id, _pick(LeadStage.values));
    }
  }

  void _friend() {
    final guests = gym.guestsOf(_me);
    guests.isNotEmpty && _maybe
        ? store.cancelInvite(guests.first.id)
        : store.inviteFriend(
            name: 'Bo Lund',
            at: _ahead,
            phone: '55577 ${10000 + _rng.nextInt(90000)}',
          );
  }

  void _repair() {
    final job = _pick(gym.tickets).id;
    switch (_rng.nextInt(7)) {
      case 0:
        store.reportIssue(
          title: 'It squeaks',
          zone: Zone.machines,
          machineId: _pick(gym.machines).id,
          unusable: _maybe,
        );
      case 1:
        store.reportIssue(
          title: 'It is stuck',
          zone: Zone.lockers,
          lockerNumber: 1 + _rng.nextInt(gym.lockers.length),
        );
      case 2:
        store.startJob(job);
      case 3:
        store.waitForParts(job, 'A spring.', cost: _upTo(900));
      case 4:
        store.finishJob(job, fix: '', cost: _upTo(900));
      case 5:
        store.serviceMachine(_pick(gym.machines).id);
      default:
        store.tickRound(_pick(gym.rounds).id);
    }
  }

  void _books() {
    switch (_rng.nextInt(3)) {
      case 0:
        store.addExpense(
          '',
          _pick(ExpenseKind.values),
          _upTo(5000),
          on: t.subtract(Duration(days: _upTo(50))),
        );
      case 1:
        store.restock(_pick(gym.products).id, _upTo(20), cost: _upTo(900));
      default:
        store.removeExpense(_pick(gym.expenses).id);
    }
  }

  void _runClub() {
    switch (_rng.nextInt(7)) {
      case 0:
        store.setActive(_few, active: false);
      case 1:
        final off = gym.people.where((p) => !p.active).toList();
        if (off.isNotEmpty) store.setActive(_pick(off).id, active: true);
      case 2:
        store.hire(
          name: 'Ana Sol',
          role: Role.trainer,
          work: const StaffProfile(id: '', title: '', sessionRate: 900),
        );
      case 3:
        store.announce(title: 'Hi', body: '', audience: [_pick(Role.values)]);
      case 4:
        store.setAccess(
          Role.reception,
          _pick(Permission.values),
          allowed: _rng.nextInt(4) > 0,
        );
      case 5:
        store.resetAccess();
      default:
        store.assignCoach(_few, _pick(gym.withRole(Role.trainer)).id);
    }
  }

  void _train() {
    switch (_rng.nextInt(4)) {
      case 0:
        store.assignProgram(_few, _pick(gym.programs).id);
      case 1:
        store.followProgram(_pick(gym.programs).id);
      case 2:
        store.restartProgram();
      default:
        store.finishWorkout(
          name: 'Legs',
          start: t.subtract(const Duration(minutes: 50)),
          minutes: 50,
          programId: gym.assignments[_me]?.programId,
          sets: [
            LoggedSet(
              exerciseId: _pick(exerciseLibrary).id,
              kg: 5.0 * _upTo(30),
              reps: 1 + _upTo(12),
            ),
          ],
        );
    }
  }

  void _eat() {
    switch (_rng.nextInt(4)) {
      case 0:
        store.addDietNote(_few, 'Good.');
      case 1:
        store.saveDiet(gym.dietOf(_few));
      case 2:
        store.addWater(250 * (_upTo(4) - 1));
      default:
        store.logMeal(
          _pick(foodLibrary).id,
          _pick(MealSlot.values),
          at: t.subtract(Duration(hours: _upTo(40))),
        );
    }
  }

  void _talk() {
    switch (_rng.nextInt(4)) {
      case 0:
        store.sendMessage(_pick(gym.team).id, 'Hello');
      case 1:
        store.review(_pick(gym.withRole(Role.trainer)).id, 1 + _upTo(4));
      case 2:
        store.addHandover('Towels.');
      default:
        store.cheer(_pick(gym.feed).id);
    }
  }

  /// Everything that is not the same after the app was closed and opened.
  String? _lostInSaving() {
    var read = seedGym(t);
    for (final shelf in gymShelves) {
      read = shelf.read(read, jsonDecode(shelf.encode(gym)) as Object);
    }
    final lost = [
      for (final shelf in gymShelves)
        if (shelf.encode(read) != shelf.encode(gym)) shelf.key,
    ];
    return lost.isEmpty ? null : 'not saved as it was: $lost';
  }
}

// What has to be true at any moment ------------------------------------------

Iterable<String> troubles(GymState g, DateTime t) => [
  ..._crowded(g, t),
  ..._belowZero(g),
  ..._unknown(g),
  ..._twins(g),
  ..._wrongBooks(g),
];

/// Nobody is in two places at once, and no class is above its capacity.
Iterable<String> _crowded(GymState g, DateTime t) sync* {
  final busy = <String, List<(DateTime, DateTime, String)>>{};
  for (final s in g.sessions) {
    if (s.booked.length > s.capacity) yield '${s.id} is too full';
    final names = [...s.booked, ...s.waitlist];
    if (names.toSet().length < names.length) yield '${s.id} has someone twice';
    if (!s.isOpenAt(t)) continue;
    for (final id in s.booked) {
      (busy[id] ??= []).add((s.start, s.end, s.id));
    }
  }
  for (final a in g.appointments) {
    if (!a.isOpen || a.start.isBefore(t)) continue;
    (busy[a.memberId] ??= []).add((a.start, a.end, a.id));
  }
  for (final MapEntry(key: who, value: all) in busy.entries) {
    all.sort((a, b) => a.$1.compareTo(b.$1));
    for (var i = 1; i < all.length; i++) {
      if (all[i].$1.isBefore(all[i - 1].$2)) {
        yield '$who is in ${all[i - 1].$3} and ${all[i].$3}';
      }
    }
  }
  final inside = [for (final v in g.inside) v.personId];
  if (inside.toSet().length < inside.length) yield 'someone is inside twice';
  final keys = [for (final l in g.lockers) ?l.memberId];
  if (keys.toSet().length < keys.length) yield 'someone has two lockers';
}

Iterable<String> _belowZero(GymState g) => [
  for (final p in g.products)
    if (p.stock < 0 || p.sold < 0) 'stock of ${p.id}',
  for (final p in g.profiles.values)
    if (p.ptCredits < 0 || p.xp < 0) 'credits or points of ${p.id}',
  for (final m in g.memberships.values)
    if (m.freezeDaysLeft < 0 || m.guestPassesLeft < 0)
      'freeze days or passes of ${m.memberId}',
  for (final p in g.promos)
    if (p.used > p.limit) 'code ${p.id}',
  for (final p in g.payments)
    if (p.amount < 0) 'payment ${p.id}',
];

/// Ids that lead nowhere.
Iterable<String> _unknown(GymState g) {
  final people = {for (final p in g.people) p.id};
  Iterable<String> missing(
    String what,
    Iterable<String?> ids,
    Set<String> of,
  ) => [
    for (final id in ids)
      if (id != null && !of.contains(id)) '$what: $id is unknown',
  ];
  return [
    ...missing('people', [
      for (final s in g.sessions) ...[
        s.trainerId,
        ...s.booked,
        ...s.waitlist,
        ...s.attended,
      ],
      for (final a in g.appointments) ...[a.memberId, a.staffId],
      for (final v in g.visits) ...[v.personId, v.by],
      for (final p in g.payments) ...[p.personId, p.by],
      for (final i in g.invoices) i.memberId,
      for (final l in g.lockers) l.memberId,
      for (final l in g.leads) ...[l.personId, l.invitedBy],
      for (final k in g.tickets) ...[
        k.reporterId,
        k.assigneeId,
        for (final u in k.updates) u.by,
      ],
      for (final a in g.assignments.values) ...[a.memberId, a.by],
      for (final w in g.workouts) w.memberId,
      for (final m in g.meals) m.memberId,
      for (final n in g.notices) n.to,
      for (final m in g.messages) ...[m.from, m.to],
      for (final f in g.feed) ...[f.authorId, ...f.cheers],
      for (final e in g.audit) e.by,
      for (final p in g.profiles.values) ...[p.trainerId, p.nutritionistId],
      ...g.memberships.keys,
    ], people),
    ...missing(
      'plans',
      [for (final m in g.memberships.values) m.planId],
      {for (final p in g.plans) p.id},
    ),
    ...missing(
      'classes',
      [for (final l in g.leads) l.sessionId],
      {for (final s in g.sessions) s.id},
    ),
    ...missing(
      'machines',
      [for (final k in g.tickets) k.machineId],
      {for (final m in g.machines) m.id},
    ),
    ...missing(
      'programmes',
      [for (final a in g.assignments.values) a.programId],
      {for (final p in g.programs) p.id},
    ),
  ];
}

/// Two things with the same id.
Iterable<String> _twins(GymState g) => [
  for (final (what, ids) in [
    ('people', [for (final x in g.people) x.id]),
    ('classes', [for (final x in g.sessions) x.id]),
    ('visits', [for (final x in g.visits) x.id]),
    ('payments', [for (final x in g.payments) x.id]),
    ('invoices', [for (final x in g.invoices) x.id]),
    ('expenses', [for (final x in g.expenses) x.id]),
    ('leads', [for (final x in g.leads) x.id]),
    ('notices', [for (final x in g.notices) x.id]),
    ('accounts of leads', [for (final x in g.leads) ?x.personId]),
  ])
    if (ids.toSet().length < ids.length) 'twins in $what',
];

/// Last month and everything after it is added up from single entries, and the
/// lists are in order.
Iterable<String> _wrongBooks(GymState g) sync* {
  for (final m in g.months) {
    if (m.month.isBefore(DateTime(2027, 2))) continue;
    final end = DateTime(m.month.year, m.month.month + 1);
    if (m.total != g.revenue(m.month, end)) yield 'revenue of ${m.month}';
    if (m.expenses != g.spent(m.month, end)) yield 'expenses of ${m.month}';
  }
  bool falls(Iterable<DateTime> days) {
    DateTime? last;
    for (final d in days) {
      if (last != null && d.isAfter(last)) return false;
      last = d;
    }
    return true;
  }

  if (!falls(g.payments.map((p) => p.at))) yield 'payments out of order';
  if (!falls(g.expenses.map((e) => e.on))) yield 'expenses out of order';
  if (!falls(g.visits.map((v) => v.inAt))) yield 'visits out of order';
  if (!falls(g.notices.map((n) => n.at))) yield 'notices out of order';
  if (!falls(g.sessions.reversed.map((s) => s.start))) {
    yield 'classes out of order';
  }
}

void main() {
  for (var seed = 1; seed <= _clubs; seed++) {
    test('a club where anybody does anything, $seed', () async {
      final chaos = Chaos(seed);
      await chaos.run(_steps);
      // It only means something when things worked and rules were in the way.
      expect(chaos.worked, greaterThan(_steps ~/ 3));
      expect(chaos.refused, anyElement(contains('at the same time')));
    });
  }
}
