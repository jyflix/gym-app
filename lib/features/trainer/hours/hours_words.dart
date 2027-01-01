import '../../../core/format.dart';
import '../../../data/data.dart';
import '../today/duty.dart';
import '../today/words.dart';

/// Hours move in steps of half an hour.
const hoursStep = 30;

/// A working day is at least this long.
const shortestShift = 60;

const _names = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "Monday to Saturday", "Monday, Wednesday and Friday", "every day".
String daysInWords(Set<int> days) {
  final on = days.toList()..sort();
  if (on.isEmpty) return 'never';
  if (on.length == 7) return 'every day';
  // Runs of neighbours, so most weeks fit in three words.
  final runs = <List<int>>[];
  for (final d in on) {
    runs.isNotEmpty && runs.last.last == d - 1
        ? runs.last.add(d)
        : runs.add([d]);
  }
  final parts = [
    for (final r in runs)
      if (r.length > 2)
        '${_names[r.first - 1]} to ${_names[r.last - 1]}'
      else
        for (final d in r) _names[d - 1],
  ];
  return parts.length == 1
      ? parts.first
      : '${parts.take(parts.length - 1).join(', ')} and ${parts.last}';
}

/// What these hours mean for people who want to book, in one or two sentences.
String bookingWords(int start, int end, Set<int> days) {
  if (days.isEmpty) return 'You have no working days, so nobody can book you.';
  final last = start + ((end - start) ~/ 60 - 1) * 60;
  final words = daysInWords(days);
  final when = days.length == 7
      ? words
      // "From Monday to Saturday", but "on Monday and Thursday to Saturday".
      : !words.contains(' and ') && words.contains(' to ')
      ? 'from $words'
      : 'on $words';
  String at(int minute) => unbroken(Fmt.minuteOfDay(minute));
  return last == start
      ? 'People can book you $when, for one session at ${at(start)}.'
      : 'People can book you $when. The first session starts at ${at(start)}, the last one at ${at(last)}.';
}

/// A planned class or session as a stretch of the day, for the stack above the
/// bar.
typedef Booked = ({int weekday, int from, int to});

/// Everything planned in the next seven days.
List<Booked> bookedAhead(GymState g, String staffId, DateTime t) => [
  for (final day in daysAhead(t, 7))
    for (final d in dutiesOn(g, staffId, day))
      if (d.end.isAfter(t))
        (
          weekday: day.weekday,
          from: d.start.hour * 60 + d.start.minute,
          to:
              d.start.hour * 60 +
              d.start.minute +
              d.end.difference(d.start).inMinutes,
        ),
];

/// Whether [b] lies outside these working hours.
bool isOutside(Booked b, int start, int end, Set<int> days) =>
    !days.contains(b.weekday) || b.from < start || b.to > end;
