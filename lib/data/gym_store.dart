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
  void catchUp() => state = _catchUp(state, now());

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

    // Classes that are over, and the next two weeks.
    if (g.sessions.any(
      (s) =>
          s.end.isBefore(t) &&
          (s.status == SessionStatus.scheduled ||
              (s.status == SessionStatus.live &&
                  t.difference(s.end).inHours >= 1)),
    )) {
      g = g.copyWith(
        sessions: [
          for (final s in g.sessions)
            s.end.isBefore(t) &&
                    (s.status == SessionStatus.scheduled ||
                        (s.status == SessionStatus.live &&
                            t.difference(s.end).inHours >= 1))
                ? s.copyWith(
                    status: SessionStatus.done,
                    attended: s.attended.isEmpty ? s.booked : s.attended,
                  )
                : s,
        ],
      );
    }
    final planned = g.sessions.isEmpty ? today : dayOf(g.sessions.last.start);
    if (daysBetween(today, planned) < 12) {
      final old = DateTime(today.year, today.month, today.day - 35);
      g = g.copyWith(sessions: extendTimetable(g, t));
      g = g.copyWith(
        sessions: [
          for (final s in g.sessions)
            if (s.start.isAfter(old)) s,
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

    // Pauses that ran out, and renewals.
    final memberships = <String, Membership>{};
    final renewals = <Payment>[];
    var changed = false;
    for (final MapEntry(key: id, value: m) in g.memberships.entries) {
      var next = m;
      if (m.frozenUntil != null && !t.isBefore(m.frozenUntil!)) {
        next = next.thaw(m.frozenUntil!);
      }
      final plan = g.planById(next.planId);
      // The demo's expired members stay expired: only renew what ran out while
      // the app was closed.
      while (plan != null &&
          next.autoRenew &&
          !next.cancelled &&
          next.end.isBefore(t) &&
          t.difference(next.end).inDays < 1) {
        renewals.add(
          Payment(
            id: 'p_auto_${id}_${next.end.millisecondsSinceEpoch ~/ 1000}',
            personId: id,
            who: g.person(id).name,
            amount: plan.price,
            kind: PayKind.membership,
            method: PayMethod.card,
            at: next.end,
            lines: [
              SaleLine(name: '${plan.name} plan', qty: 1, price: plan.price),
            ],
          ),
        );
        next = next.copyWith(
          start: next.end,
          end: addMonths(next.end, plan.months),
        );
      }
      changed |= !identical(next, m);
      memberships[id] = next;
    }
    if (changed) {
      g = g.copyWith(
        memberships: memberships,
        payments: renewals.isEmpty
            ? null
            : ([...renewals, ...g.payments]
                ..sort((a, b) => b.at.compareTo(a.at))),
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
          .where((m) => !m.end.isBefore(from) && m.end.isBefore(to))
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
  GymState? _saved;
  Timer? _timer;

  void _soon() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 900), flush);
  }

  /// Writes what is pending now. Call it when the app goes to the background.
  Future<void> flush() async {
    _timer?.cancel();
    final vault = _ref.read(bootProvider).vault;
    final now = _ref.read(gymProvider);
    final before = _saved;
    _saved = now;
    for (final shelf in gymShelves) {
      if (before != null && identical(shelf.pick(before), shelf.pick(now))) {
        continue;
      }
      await vault.write('gym.${shelf.key}', shelf.encode(now));
    }
    if (before == null) await vault.write('schema', '${Boot.schema}');
  }
}

final gymSaverProvider = Provider<GymSaver>(GymSaver.new);
