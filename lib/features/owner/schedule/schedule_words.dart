import '../../../core/core.dart';
import '../../../data/data.dart';
import 'week_plan.dart';

/// Monday, for 1.
String dayName(int weekday) => Fmt.weekday(DateTime(2024, 1, weekday));

/// "a third full".
String fullWords(double fill) => switch (fill) {
  < .1 => 'almost empty',
  < .22 => 'a fifth full',
  < .29 => 'a quarter full',
  < .42 => 'a third full',
  < .58 => 'half full',
  < .71 => 'two thirds full',
  < .83 => 'three quarters full',
  < .95 => 'almost full',
  _ => 'full',
};

/// "Tuesday 11 am".
String slotTime(ClassSlot s) =>
    '${dayName(s.weekday)} ${Fmt.minuteOfDay(s.minute)}';

/// The one thing about the week that is worth knowing, and the class it is
/// about.
({String line, String detail, PlannedClass? about}) weekAdvice(
  WeekPlan plan,
  GymState g,
) {
  String who(PlannedClass c) =>
      '${c.type.name} with ${g.person(c.slot.trainerId).firstName}';
  if (plan.classes.isEmpty) {
    return (
      line: 'Your week is still empty',
      detail: 'Add a class and people can book it right away.',
      about: null,
    );
  }
  final low = plan.weakest;
  if (low != null && (low.fill ?? 1) < .5) {
    return (
      line: '${slotTime(low.slot)} is usually ${fullWords(low.fill ?? 0)}',
      detail: who(low),
      about: low,
    );
  }
  final top = plan.fullest;
  if (top != null && (top.fill ?? 0) >= .83) {
    return (
      line: '${slotTime(top.slot)} is usually ${fullWords(top.fill ?? 0)}',
      detail: '${who(top)}. Maybe there is room for a second one.',
      about: top,
    );
  }
  return (
    line: top == null
        ? '${Fmt.count(plan.classes.length, 'class', 'classes')} a week'
        : 'Every class is at least half full',
    detail: top == null
        ? 'How full they are shows after the first two weeks.'
        : 'Nothing needs you here.',
    about: null,
  );
}

/// Why a coach is a bad choice, in one word and in a sentence.
typedef Trouble = ({String short, String long});

Trouble? _offHours(GymState g, String id, int weekday, int from, int to) {
  final work = g.staff[id];
  if (work == null) return null;
  final name = g.person(id).firstName;
  if (work.daysOff.contains(weekday)) {
    return (short: 'Off', long: '$name is off on ${dayName(weekday)}s.');
  }
  if (from < work.startMinute || to > work.endMinute) {
    return (
      short: 'Off',
      long:
          '$name works from ${Fmt.minuteOfDay(work.startMinute)} to ${Fmt.minuteOfDay(work.endMinute)}.',
    );
  }
  return null;
}

/// What speaks against a coach for a weekly class. Null when they are free.
Trouble? weeklyTrouble(
  GymState g,
  String id, {
  required int weekday,
  required int minute,
  required int minutes,
  String? exceptSlot,
}) {
  final to = minute + minutes;
  final off = _offHours(g, id, weekday, minute, to);
  if (off != null) return off;
  final name = g.person(id).firstName;
  for (final s in g.slots) {
    if (s.id == exceptSlot || s.trainerId != id || s.weekday != weekday) {
      continue;
    }
    final type = g.classType(s.typeId);
    if (s.minute < to && s.minute + type.minutes > minute) {
      return (
        short: 'Busy',
        long:
            '$name teaches ${type.name} at ${Fmt.minuteOfDay(s.minute)} that day.',
      );
    }
  }
  final t = now();
  for (final a in g.appointments) {
    if (a.staffId != id ||
        !a.isOpen ||
        a.start.isBefore(t) ||
        a.start.weekday != weekday) {
      continue;
    }
    final at = a.start.hour * 60 + a.start.minute;
    if (at < to && at + a.minutes > minute) {
      return (
        short: 'Busy',
        long:
            '$name has a session with ${g.person(a.memberId).firstName} on ${Fmt.date(a.start)} at ${Fmt.time(a.start)}.',
      );
    }
  }
  return null;
}

/// What speaks against a coach for one date. Null when they are free.
Trouble? dateTrouble(GymState g, String id, ClassSession s) {
  final from = s.start.hour * 60 + s.start.minute;
  final off = _offHours(g, id, s.start.weekday, from, from + s.minutes);
  if (off != null) return off;
  final name = g.person(id).firstName;
  for (final x in g.sessionsBy(id, s.start)) {
    if (x.id != s.id && x.start.isBefore(s.end) && x.end.isAfter(s.start)) {
      return (
        short: 'Busy',
        long:
            '$name teaches ${g.classType(x.typeId).name} at ${Fmt.time(x.start)}.',
      );
    }
  }
  for (final a in g.appointmentsOf(id, on: s.start)) {
    if (a.isOpen && a.start.isBefore(s.end) && a.end.isAfter(s.start)) {
      return (
        short: 'Busy',
        long:
            '$name has a session with ${g.person(a.memberId).firstName} at ${Fmt.time(a.start)}.',
      );
    }
  }
  return null;
}

/// Everyone who can teach, and whoever does already.
List<Person> coaches(GymState g, {String? and}) => [
  for (final p in g.team)
    if (p.role == Role.trainer || p.id == and) p,
];
