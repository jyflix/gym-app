import 'dart:math' as math;

import '../../../core/format.dart';
import '../../../data/data.dart';

/// Something a trainer has to be at: a class or a one-to-one.
sealed class Duty {
  const Duty();

  String get id;
  DateTime get start;
  DateTime get end;

  /// The screen that runs it.
  String get route;

  bool isOnAt(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  bool isOverAt(DateTime t) => !t.isBefore(end);
}

class ClassDuty extends Duty {
  const ClassDuty(this.session);

  final ClassSession session;

  @override
  String get id => session.id;
  @override
  DateTime get start => session.start;
  @override
  DateTime get end => session.end;
  @override
  String get route => '/trainer/class/$id';
}

class MeetingDuty extends Duty {
  const MeetingDuty(this.appointment);

  final Appointment appointment;

  @override
  String get id => appointment.id;
  @override
  DateTime get start => appointment.start;
  @override
  DateTime get end => appointment.end;
  @override
  String get route => '/trainer/session/$id';
}

/// Everything this trainer said yes to on [day], by time.
List<Duty> dutiesOn(GymState g, String trainerId, DateTime day) => <Duty>[
  for (final s in g.sessionsBy(trainerId, day)) ClassDuty(s),
  for (final a in g.appointmentsOf(trainerId, on: day))
    if (a.status != AppointmentStatus.requested &&
        a.status != AppointmentStatus.cancelled)
      MeetingDuty(a),
]..sort((a, b) => a.start.compareTo(b.start));

/// What is going on at [t], or what comes next. Null when nothing is planned.
Duty? nextDuty(GymState g, String trainerId, DateTime t) {
  // Both lists are kept in order of their start.
  final klass = g.sessions
      .where(
        (s) =>
            s.trainerId == trainerId &&
            (s.status == SessionStatus.scheduled ||
                s.status == SessionStatus.live) &&
            s.end.isAfter(t),
      )
      .firstOrNull;
  final meeting = g.appointments
      .where(
        (a) =>
            a.staffId == trainerId &&
            a.status == AppointmentStatus.confirmed &&
            a.end.isAfter(t),
      )
      .firstOrNull;
  if (klass == null) return meeting == null ? null : MeetingDuty(meeting);
  if (meeting == null || klass.start.isBefore(meeting.start)) {
    return ClassDuty(klass);
  }
  return MeetingDuty(meeting);
}

/// What already happens between [from] and [to], or null when it is free.
/// Requests that nobody answered don't count.
Duty? clashWith(
  GymState g,
  String trainerId,
  DateTime from,
  DateTime to, {
  String? except,
}) => dutiesOn(g, trainerId, from)
    .where(
      (d) =>
          d.id != except &&
          d.start.isBefore(to) &&
          d.end.isAfter(from) &&
          switch (d) {
            ClassDuty() => true,
            MeetingDuty(:final appointment) => appointment.isOpen,
          },
    )
    .firstOrNull;

/// Requests waiting for an answer, soonest first.
List<Appointment> requestsFor(GymState g, String trainerId) => [
  for (final a in g.appointmentsOf(trainerId))
    if (a.status == AppointmentStatus.requested) a,
];

/// A stretch of one day: a [duty], or free time when that is null.
class DaySlot {
  const DaySlot(this.from, this.to, [this.duty]);

  final DateTime from;
  final DateTime to;
  final Duty? duty;

  bool get isFree => duty == null;
  Duration get length => to.difference(from);
  bool isOnAt(DateTime t) => !t.isBefore(from) && t.isBefore(to);

  /// Share of this stretch that has passed, 0 to 1.
  double passedAt(DateTime t) {
    final all = length.inSeconds;
    return all <= 0
        ? (t.isBefore(from) ? 0 : 1)
        : (t.difference(from).inSeconds / all).clamp(0, 1);
  }
}

/// Lays [duties] end to end with the free time between them, from [opens] to
/// [closes]. Gaps shorter than [least] are left out.
List<DaySlot> slotsOf(
  List<Duty> duties, {
  DateTime? opens,
  DateTime? closes,
  Duration least = const Duration(minutes: 15),
}) {
  final out = <DaySlot>[];
  var at = opens;
  for (final d in duties) {
    if (at != null && d.start.difference(at) >= least) {
      out.add(DaySlot(at, d.start));
    }
    out.add(DaySlot(d.start, d.end, d));
    at = at == null || d.end.isAfter(at) ? d.end : at;
  }
  if (at != null && closes != null && closes.difference(at) >= least) {
    out.add(DaySlot(at, closes));
  }
  return out;
}

/// When [work] starts and ends on [day]. Null on a day off.
({DateTime opens, DateTime closes})? shiftOn(StaffProfile? work, DateTime day) {
  if (work == null || work.daysOff.contains(day.weekday)) return null;
  DateTime at(int minute) =>
      DateTime(day.year, day.month, day.day, minute ~/ 60, minute % 60);
  return (opens: at(work.startMinute), closes: at(work.endMinute));
}

/// The next [count] days, starting today.
List<DateTime> daysAhead(DateTime t, int count) => [
  for (var i = 0; i < count; i++) DateTime(t.year, t.month, t.day + i),
];

/// "3 sessions and a class", or null when the day is empty.
String? dayInWords(List<Duty> duties) {
  final classes = duties.whereType<ClassDuty>().length;
  final meetings = duties.length - classes;
  final parts = [
    if (meetings > 0) Fmt.count(meetings, 'session'),
    if (classes > 0) Fmt.count(classes, 'class', 'classes'),
  ];
  return parts.isEmpty ? null : parts.join(', ');
}

/// Height of a free stretch on the timeline. Long gaps are taller, but not in
/// proportion: an empty morning should not push the evening off the screen. A
/// [quiet] one has passed, or is too short to use.
double gapHeight(Duration length, {required bool quiet}) {
  final hours = length.inMinutes / 60;
  return quiet ? math.min(26, 8 + hours * 12) : math.min(84, 44 + hours * 7);
}
