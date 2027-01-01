import '../../../core/format.dart';
import '../../../data/data.dart';

/// Consults of a nutritionist that were agreed on for [day], by time.
List<Appointment> consultsOn(GymState g, String staffId, DateTime day) => [
  for (final a in g.appointmentsOf(staffId, on: day))
    if (a.status != AppointmentStatus.requested &&
        a.status != AppointmentStatus.cancelled)
      a,
];

/// The consult that is going on at [t], or the one that comes next.
Appointment? nextConsult(GymState g, String staffId, DateTime t) => g
    .appointmentsOf(staffId)
    .where((a) => a.status == AppointmentStatus.confirmed && a.end.isAfter(t))
    .firstOrNull;

/// Consults that are over and still need a note, oldest first.
List<Appointment> unwritten(GymState g, String staffId, DateTime t) => [
  for (final a in g.appointmentsOf(staffId))
    if (a.status == AppointmentStatus.confirmed && !a.end.isAfter(t)) a,
];

/// People who asked for a consult, soonest first.
List<Appointment> requestsFor(GymState g, String staffId) => [
  for (final a in g.appointmentsOf(staffId))
    if (a.status == AppointmentStatus.requested) a,
];

/// Why a requested time does not work for the nutritionist. Null when it does.
String? clashOf(GymState g, Appointment a, DateTime t) {
  if (a.start.isBefore(t)) return 'This time has passed. Agree on a new one.';
  for (final other in g.appointmentsOf(a.staffId, on: a.start)) {
    if (other.id != a.id &&
        other.status == AppointmentStatus.confirmed &&
        other.start.isBefore(a.end) &&
        other.end.isAfter(a.start)) {
      return '${g.person(other.memberId).firstName} has your time at ${Fmt.time(other.start)}';
    }
  }
  final work = g.staff[a.staffId];
  if (work == null) return null;
  if (work.daysOff.contains(a.start.weekday)) {
    return 'You are off on ${Fmt.weekday(a.start)}s';
  }
  final from = a.start.hour * 60 + a.start.minute;
  return from < work.startMinute || from + a.minutes > work.endMinute
      ? 'You work from ${Fmt.minuteOfDay(work.startMinute)} to ${Fmt.minuteOfDay(work.endMinute)}'
      : null;
}

/// What is left of today, for the line under the greeting.
String dayLine(GymState g, String staffId, DateTime t) {
  final all = consultsOn(g, staffId, t);
  final left = all.where((a) => a.isOpen && a.end.isAfter(t)).length;
  if (all.isEmpty) {
    final off = g.staff[staffId]?.daysOff.contains(t.weekday) ?? false;
    return off ? 'Your day off.' : 'No consults today.';
  }
  return switch (left) {
    0 => 'No more consults today.',
    1 => 'One consult to go today.',
    _ => '$left consults to go today.',
  };
}
