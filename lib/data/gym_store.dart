import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../domain/domain.dart';
import 'boot.dart';
import 'commands/base.dart';
import 'commands/building.dart';
import 'commands/club.dart';
import 'commands/desk.dart';
import 'commands/money.dart';
import 'commands/schedule.dart';
import 'commands/social.dart';
import 'commands/training.dart';
import 'commands/visits.dart';
import 'gym_queries.dart';
import 'gym_state.dart';
import 'prefs.dart';
import 'seed/seed.dart';
import 'session.dart';

export 'commands/base.dart' show GymRule;
export 'commands/schedule.dart' show BookingResult;
export 'commands/training.dart' show WorkoutResult, mealText, setText;

/// The one club every role works in. Reads are `ref.watch(gymProvider...)`,
/// changes are methods here: they check permissions and rules, tell the people
/// concerned and throw a [GymRule] with a readable reason when something is not
/// possible.
class GymStore extends GymCommands
    with
        VisitCommands,
        ScheduleCommands,
        TrainingCommands,
        MoneyCommands,
        DeskCommands,
        BuildingCommands,
        ClubCommands,
        SocialCommands {
  @override
  GymState build() {
    final boot = ref.read(bootProvider);
    Fmt.currency = boot.gym.info.currency;
    Fmt.locale = boot.gym.info.locale;
    return _catchUp(boot.gym, now());
  }

  /// Brings the club up to date after the app was closed for a while.
  void catchUp() {
    state = _catchUp(state, now());
    // A break that is over, or a renewal, can let someone in line come.
    fillSpots();
    // A friend who picked no new day doesn't keep the guest pass. By now they
    // had the time to swap one class for another.
    for (final lead in state.leads) {
      if (lead.onPass && _staysAway(lead)) returnPass(lead);
    }
  }

  static bool _staysAway(Lead lead) => switch (lead.stage) {
    LeadStage.visited || LeadStage.joined => false,
    LeadStage.lost => lead.trialAt?.isAfter(now()) ?? true,
    _ => lead.trialAt == null,
  };

  /// Starts over with a fresh demo club. Signs out.
  void resetDemo() {
    ref.read(sessionProvider.notifier).leave();
    ref.read(demoRoundProvider.notifier).next();
    ref
        .read(prefsProvider.notifier)
        .change((p) => p.copyWith(toured: const []));
    state = seedGym(now());
    Fmt.currency = state.info.currency;
    Fmt.locale = state.info.locale;
  }

  static GymState _catchUp(GymState g, DateTime t) {
    final today = dayOf(t);

    // Visits nobody closed.
    var visits = g.visits;
    if (visits.any((v) => v.isInside && t.difference(v.inAt).inHours >= 4)) {
      visits = [
        for (final v in visits)
          v.isInside && t.difference(v.inAt).inHours >= 4
              ? v.copyWith(outAt: v.inAt.add(const Duration(minutes: 80)))
              : v,
      ];
      final inside = {
        for (final v in visits)
          if (v.isInside) v.personId,
      };
      g = g.copyWith(
        visits: visits,
        lockers: [
          for (final l in g.lockers)
            l.memberId != null && !inside.contains(l.memberId)
                ? Locker(number: l.number)
                : l,
        ],
      );
    }

    // Pauses that ran out, and renewals. The traffic history ends on the day
    // before the club was last brought up to date. What had run out by then
    // stays that way.
    final last = g.traffic.isEmpty
        ? today
        : DateTime(
            g.traffic.last.day.year,
            g.traffic.last.day.month,
            g.traffic.last.day.day + 1,
          );
    final memberships = <String, Membership>{};
    final profiles = {...g.profiles};
    final renewals = <Payment>[];
    final told = <Notice>[];
    var changed = false;
    for (final MapEntry(key: id, value: m) in g.memberships.entries) {
      var next = m;
      if (m.frozenUntil != null && !t.isBefore(m.frozenUntil!)) {
        next = next.thaw(m.frozenUntil!);
      }
      final plan = g.planById(next.planId);
      final who = g.person(id);
      while (plan != null &&
          who.active &&
          next.autoRenew &&
          !next.cancelled &&
          next.frozenSince == null &&
          next.end.isBefore(t) &&
          !next.end.isBefore(last)) {
        final at = next.end;
        final key = '${id}_${at.millisecondsSinceEpoch ~/ 1000}';
        next = paidPlan(id, plan, at, old: next);
        final profile = profiles[id] ?? MemberProfile(id: id);
        profiles[id] = profile.copyWith(
          ptCredits: profile.ptCredits + plan.ptSessions,
        );
        renewals.add(
          Payment(
            id: 'p_auto_$key',
            personId: id,
            who: who.name,
            amount: plan.price,
            kind: PayKind.membership,
            method: PayMethod.card,
            at: at,
            lines: [
              SaleLine(name: '${plan.name} plan', qty: 1, price: plan.price),
            ],
          ),
        );
        told.add(
          Notice(
            id: 'o_auto_$key',
            to: id,
            at: at,
            title: 'Your plan is renewed',
            body:
                '${plan.name} for ${Fmt.money(plan.price)}, until ${Fmt.fullDate(next.end)}',
            kind: NoticeKind.payment,
            route: '/member/plan',
          ),
        );
      }
      changed |= !identical(next, m);
      memberships[id] = next;
    }
    if (changed) g = g.copyWith(memberships: memberships);
    if (renewals.isNotEmpty) {
      g = g.copyWith(
        profiles: profiles,
        payments: [...renewals, ...g.payments]
          ..sort((a, b) => b.at.compareTo(a.at)),
        notices: _withNotices(g, told),
      );
    }

    // Classes that are over, and the next two weeks.
    g = _closeClasses(g, t);
    final planned = g.sessions.isEmpty ? today : dayOf(g.sessions.last.start);
    if (daysBetween(today, planned) < 13) {
      final old = DateTime(today.year, today.month, today.day - 35);
      g = g.copyWith(sessions: extendTimetable(g, t));
      // The class a new user tried for free says that they had it.
      final tried = {for (final l in g.leads) l.sessionId};
      g = g.copyWith(
        sessions: [
          for (final s in g.sessions)
            if (s.start.isAfter(old) || tried.contains(s.id)) s,
        ],
      );
    }

    // Appointments in the past.
    if (g.appointments.any((a) => a.isOpen && a.end.isBefore(today))) {
      g = g.copyWith(
        appointments: [
          for (final a in g.appointments)
            a.isOpen && a.end.isBefore(today)
                ? a.copyWith(
                    status: a.status == AppointmentStatus.confirmed
                        ? AppointmentStatus.done
                        : AppointmentStatus.cancelled,
                  )
                : a,
        ],
      );
    }

    // Months that are over, added up from what was paid and spent.
    final open = monthOf(t);
    while (g.months.isNotEmpty && g.months.last.month.isBefore(_before(open))) {
      final last = g.months.last;
      final from = DateTime(last.month.year, last.month.month + 1);
      final to = DateTime(from.year, from.month + 1);
      final came = g.members
          .where((p) => !p.joined.isBefore(from) && p.joined.isBefore(to))
          .length;
      final left = g.memberships.values
          .where(
            (m) =>
                m.frozenSince == null &&
                !m.end.isBefore(from) &&
                m.end.isBefore(to),
          )
          .length;
      g = g.copyWith(
        months: [
          // Eleven closed ones and the running one make a year.
          ...g.months.skip(g.months.length >= 11 ? 1 : 0),
          MonthFigures(
            month: from,
            revenue: g.revenueByKind(from, to),
            expenses: g.spent(from, to),
            members: last.members + came - left,
            joined: came,
            left: left,
          ),
        ],
      );
    }

    // Notes that were taken care of a week ago.
    bool stale(HandoverNote h) =>
        h.doneAt != null && t.difference(h.doneAt!).inDays >= 7;
    if (g.handover.any(stale)) {
      g = g.copyWith(
        handover: [
          for (final h in g.handover)
            if (!stale(h)) h,
        ],
      );
    }

    // Traffic history up to yesterday.
    final counted = g.traffic.isEmpty
        ? DateTime(today.year, today.month, today.day - 1)
        : g.traffic.last.day;
    final gap = daysBetween(counted, today) - 1;
    if (gap > 0) {
      final fresh = [
        for (var i = gap.clamp(0, 70); i >= 1; i--)
          () {
            final day = DateTime(today.year, today.month, today.day - i);
            return DayTraffic(
              day: day,
              hours: [
                for (var h = 0; h < 24; h++)
                  (typicalCrowd(DateTime(day.year, day.month, day.day, h)) * .8)
                      .round(),
              ],
            );
          }(),
      ];
      g = g.copyWith(traffic: [...g.traffic, ...fresh].takeLast(98));
    }

    // An empty building means the app was closed for hours: let people in.
    if (g.insideCount < typicalCrowd(t) ~/ 3) {
      g = g.copyWith(
        visits: [...arrivals(g, t), ...g.visits]
          ..sort((a, b) => b.inAt.compareTo(a.inAt)),
      );
    }
    return g;
  }

  static List<Notice> _withNotices(GymState g, List<Notice> fresh) =>
      latestNotices(
        [...fresh, ...g.notices]..sort((a, b) => b.at.compareTo(a.at)),
      );

  /// Closes classes that are over. One where the coach ticks people off stays
  /// open for another hour.
  static GymState _closeClasses(GymState g, DateTime t) {
    bool isOver(ClassSession s) {
      final untouched =
          s.status == SessionStatus.scheduled && s.attended.isEmpty;
      final running =
          s.status == SessionStatus.scheduled || s.status == SessionStatus.live;
      return running &&
          s.end.isBefore(t) &&
          (untouched || t.difference(s.end).inHours >= 1);
    }

    final over = {
      for (final s in g.sessions)
        if (isOver(s)) s.id: s,
    };
    if (over.isEmpty) return g;
    // A new user who never came through the gate was not there.
    final missing = {
      for (final l in g.leads)
        if (l.stage == LeadStage.trial) l.personId,
    };
    return _thank(g, over.values, t).copyWith(
      sessions: [
        for (final s in g.sessions)
          if (!over.containsKey(s.id))
            s
          else
            s.copyWith(
              status: SessionStatus.done,
              attended: s.attended.isEmpty
                  ? [
                      for (final id in s.booked)
                        if (!missing.contains(id)) id,
                    ]
                  : null,
            ),
      ],
    );
  }

  /// Everyone who was ticked off gets what they get when the coach closes the
  /// class. After more than a day there are only the points.
  static GymState _thank(GymState g, Iterable<ClassSession> over, DateTime t) {
    final profiles = {...g.profiles};
    final told = <Notice>[];
    for (final s in over) {
      final type = g.classType(s.typeId);
      final thanks = classThanks(type);
      for (final id in s.attended) {
        final p = profiles[id] ?? MemberProfile(id: id);
        profiles[id] = p.copyWith(xp: p.xp + classXp(type));
        if (t.difference(s.end).inHours >= 24) continue;
        told.add(
          Notice(
            id: 'o_class_${s.id}_$id',
            to: id,
            at: s.end.add(const Duration(hours: 1)),
            title: thanks.title,
            body: thanks.body,
            kind: NoticeKind.training,
            route: '/class/${s.id}',
          ),
        );
      }
    }
    return g.copyWith(
      profiles: profiles,
      notices: told.isEmpty ? null : _withNotices(g, told),
    );
  }
}

/// The month before [month].
DateTime _before(DateTime month) => DateTime(month.year, month.month - 1);

extension on List<DayTraffic> {
  List<DayTraffic> takeLast(int n) => length <= n ? this : sublist(length - n);
}

final gymProvider = NotifierProvider<GymStore, GymState>(GymStore.new);

/// Saves changes to the device a moment after they happen. Only shelves that
/// changed are written.
class GymSaver {
  GymSaver(this._ref) {
    final boot = _ref.read(bootProvider);
    _saved = {...boot.onDevice};
    _marked = _saved.isNotEmpty;
    _subscriptions = [
      _ref.listen<GymState>(
        gymProvider,
        (_, _) => _soon(),
        fireImmediately: true,
      ),
      _ref.listen<Session>(
        sessionProvider,
        (_, s) => boot.vault.write(
          'session',
          jsonEncode({'personId': s.personId, 'welcomed': s.welcomed}),
        ),
      ),
      _ref.listen<int>(demoRoundProvider, (_, _) => _queue(_startOver)),
    ];
    _ref.onDispose(() {
      _timer?.cancel();
      for (final s in _subscriptions) {
        s.close();
      }
    });
  }

  final Ref _ref;
  late final List<ProviderSubscription<Object?>> _subscriptions;
  Timer? _timer;

  /// What is on the device, by shelf.
  late final Map<String, Object> _saved;
  late bool _marked;
  Future<void> _writing = Future.value();
  bool _quiet = false;
  bool _hurry = false;
  Completer<void>? _pause;

  /// Lets [change] happen without saving it. It goes along with the next thing
  /// someone does, or when the app is put away. Made for the club's own life:
  /// a phone has to write everything for each stranger who walks in.
  void quietly(void Function() change) {
    _quiet = true;
    try {
      change();
    } finally {
      _quiet = false;
    }
  }

  void _soon() {
    if (_quiet) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), _save);
  }

  /// Writes what is pending now. Call it when the app goes to the background.
  Future<void> flush() {
    _hurry = true;
    _goOn();
    return _save().whenComplete(() => _hurry = false);
  }

  Future<void> _save() {
    _timer?.cancel();
    return _queue(_write);
  }

  /// One after the other, so an older save never lands on top of a newer one.
  Future<void> _queue(Future<void> Function() work) =>
      _writing = _writing.then((_) => work(), onError: (_) => work());

  /// Everything but the settings goes. If the app is closed before the new club
  /// is all there, the next start opens a fresh one and not half of each.
  Future<void> _startOver() async {
    if (!_ref.mounted) return;
    _saved.clear();
    _marked = false;
    await _ref.read(bootProvider).vault.clear(keep: const {'prefs', 'session'});
  }

  /// Puts a long shelf into words a few at a time, so that the animation on
  /// screen doesn't have to wait.
  Future<void> _prepare(GymShelf shelf, GymState s) async {
    final watch = Stopwatch()..start();
    for (final _ in shelf.rows?.call(s) ?? const <String>[]) {
      if (_hurry || watch.elapsedMilliseconds < 2) continue;
      _pause = Completer();
      Timer.run(_goOn);
      await _pause!.future;
      watch.reset();
    }
  }

  /// Ends a pause. [flush] can't wait for a timer: a browser tab that is being
  /// closed has none left.
  void _goOn() {
    if (_pause?.isCompleted == false) _pause!.complete();
  }

  Future<void> _write() async {
    if (!_ref.mounted) return;
    final vault = _ref.read(bootProvider).vault;
    final now = _ref.read(gymProvider);
    for (final shelf in gymShelves) {
      final value = shelf.pick(now);
      if (identical(_saved[shelf.key], value)) continue;
      await _prepare(shelf, now);
      // What could not be written, on a full phone, is tried again next time.
      if (await vault.write('gym.${shelf.key}', shelf.encode(now))) {
        _saved[shelf.key] = value;
      }
    }
    if (_marked || _saved.length < gymShelves.length) return;
    _marked = await vault.write('schema', '${Boot.schema}');
  }
}

final gymSaverProvider = Provider<GymSaver>(GymSaver.new);
