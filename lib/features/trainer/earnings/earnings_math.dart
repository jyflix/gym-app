import '../../../data/data.dart';

/// What a trainer earned in one month: fixed pay, and a share of every session
/// that took place.
class Earnings {
  const Earnings({
    required this.month,
    required this.pay,
    required this.perSession,
    required this.finished,
    required this.ahead,
    required this.classes,
    required this.guests,
  });

  final DateTime month;

  /// Fixed pay for the whole month.
  final int pay;

  /// Their share of one session.
  final int perSession;

  /// Sessions that took place, by time.
  final List<Appointment> finished;

  /// How many more are booked before the month ends.
  final int ahead;

  /// Classes given, and how many people came to them in total.
  final int classes;
  final int guests;

  int get commission => finished.length * perSession;
  int get total => pay + commission;

  /// What the booked sessions will add.
  int get expected => ahead * perSession;
}

/// A trainer's share of one session, in whole currency units.
int shareOf(StaffProfile work) =>
    (work.sessionRate * work.commission / 100).round();

/// Whether [a] is paid: it took place and was not a free tour.
bool _paid(Appointment a) =>
    a.status == AppointmentStatus.done && a.kind != AppointmentKind.tour;

/// The month of [t], worked out from sessions and classes.
Earnings earningsIn(GymState g, String staffId, DateTime t) {
  final from = monthOf(t);
  final to = DateTime(from.year, from.month + 1);
  bool within(DateTime at) => !at.isBefore(from) && at.isBefore(to);
  final work = g.staff[staffId];
  final mine = [
    for (final a in g.appointmentsOf(staffId))
      if (within(a.start)) a,
  ];
  final given = [
    for (final s in g.sessions)
      if (s.trainerId == staffId &&
          s.status == SessionStatus.done &&
          within(s.start))
        s,
  ];
  return Earnings(
    month: from,
    pay: work?.monthlyPay ?? 0,
    perSession: work == null ? 0 : shareOf(work),
    finished: [
      for (final a in mine)
        if (_paid(a)) a,
    ],
    ahead: mine
        .where(
          (a) =>
              a.status == AppointmentStatus.confirmed &&
              a.kind != AppointmentKind.tour &&
              a.end.isAfter(t),
        )
        .length,
    classes: given.length,
    guests: given.fold(0, (sum, s) => sum + s.attended.length),
  );
}

/// Sessions that took place in one week, and what they paid.
typedef PaidWeek = ({DateTime monday, int sessions, int amount});

/// The last [count] weeks up to [t], oldest first. Weeks before the first paid
/// session are left out.
List<PaidWeek> paidWeeks(
  GymState g,
  String staffId,
  DateTime t, {
  int count = 6,
}) {
  final work = g.staff[staffId];
  final each = work == null ? 0 : shareOf(work);
  final tally = <DateTime, int>{};
  for (final a in g.appointmentsOf(staffId)) {
    if (!_paid(a)) continue;
    tally.update(weekOf(a.start), (n) => n + 1, ifAbsent: () => 1);
  }
  final now = weekOf(t);
  final weeks = [
    for (var i = count - 1; i >= 0; i--)
      DateTime(now.year, now.month, now.day - 7 * i),
  ];
  return [
    for (final monday in weeks.skipWhile((w) => !tally.containsKey(w)))
      (
        monday: monday,
        sessions: tally[monday] ?? 0,
        amount: (tally[monday] ?? 0) * each,
      ),
  ];
}
