import '../../../core/format.dart';
import '../../../data/data.dart';
import '../people/words.dart';

/// What someone on the team did in the running month, and what that costs.
class StaffMonth {
  const StaffMonth({
    required this.sessions,
    required this.each,
    required this.share,
    required this.classes,
    required this.guests,
    required this.fill,
    required this.taken,
    required this.payments,
    required this.checkIns,
    required this.fixed,
    required this.open,
    required this.pay,
  });

  /// One-to-one sessions that took place.
  final int sessions;

  /// The price of one, and the part of it they get.
  final int each;
  final int share;

  final int classes;

  /// How many people came to them in all, and how full they were, 0 to 1.
  final int guests;
  final double fill;

  /// Money they took at the front desk, in how many payments.
  final int taken;
  final int payments;
  final int checkIns;

  /// Repairs.
  final int fixed;
  final int open;

  /// Fixed pay for the month.
  final int pay;

  int get brought => sessions * each;
  int get commission => sessions * share;
  int get cost => pay + commission;

  factory StaffMonth.of(GymState g, String id, DateTime t) {
    final from = monthOf(t);
    final to = DateTime(from.year, from.month + 1);
    bool within(DateTime? d) =>
        d != null && !d.isBefore(from) && d.isBefore(to);
    final work = g.staff[id];
    final given = [
      for (final s in g.sessions)
        if (s.trainerId == id &&
            s.status == SessionStatus.done &&
            within(s.start))
          s,
    ];
    final spots = given.fold(0, (sum, s) => sum + s.capacity);
    final guests = given.fold(0, (sum, s) => sum + s.attended.length);
    final takings = [
      for (final p in g.payments)
        if (p.by == id && within(p.at)) p,
    ];
    final jobs = [
      for (final k in g.tickets)
        if (k.assigneeId == id) k,
    ];
    return StaffMonth(
      sessions: g
          .appointmentsOf(id)
          .where(
            (a) =>
                a.status == AppointmentStatus.done &&
                a.kind != AppointmentKind.tour &&
                within(a.start),
          )
          .length,
      each: work?.sessionRate ?? 0,
      share: work == null ? 0 : shareOf(work),
      classes: given.length,
      guests: guests,
      fill: spots == 0 ? 0 : guests / spots,
      taken: takings.fold(0, (sum, p) => sum + p.net),
      payments: takings.length,
      checkIns: g.visits.where((v) => v.by == id && within(v.inAt)).length,
      fixed: jobs.where((k) => !k.isOpen && within(k.closed)).length,
      open: jobs.where((k) => k.isOpen).length,
      pay: work?.monthlyPay ?? 0,
    );
  }
}

/// What someone gets for one session, in whole currency units.
int shareOf(StaffProfile work) =>
    (work.sessionRate * work.commission / 100).round();

/// Whether people book this role by the hour and it earns a share of that.
bool earnsShare(Role role) => role == Role.trainer || role == Role.nutritionist;

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "Sunday off", "Saturday and Sunday off", "every day".
String daysOffWords(List<int> daysOff) {
  final off = {
    for (final d in daysOff)
      if (d > 0 && d < 8) d,
  }.toList()..sort();
  return switch (off.length) {
    0 => 'every day',
    7 => 'no working days',
    > 3 =>
      'only ${inWords([for (var d = 1; d < 8; d++)
        if (!off.contains(d)) _days[d - 1]])}',
    _ => '${inWords([for (final d in off) _days[d - 1]])} off',
  };
}

/// "6 am to 8 pm".
String hoursWords(StaffProfile work) =>
    '${atMinute(work.startMinute)} to ${atMinute(work.endMinute)}';

/// Whether someone is at work, and until or from when.
({bool here, String words}) presenceWords(StaffProfile? work, DateTime t) {
  if (work == null) return (here: false, words: 'No working hours yet');
  if (work.worksAt(t)) {
    return (here: true, words: 'At work until ${atMinute(work.endMinute)}');
  }
  for (var d = 0; d < 8; d++) {
    final start = DateTime(t.year, t.month, t.day + d, 0, work.startMinute);
    if (start.isAfter(t) && !work.daysOff.contains(start.weekday)) {
      final at = unbroken(Fmt.time(start));
      return (
        here: false,
        words: d == 0 ? 'Starts at $at' : 'Back ${dayWords(start)} at $at',
      );
    }
  }
  return (here: false, words: 'No working days');
}
