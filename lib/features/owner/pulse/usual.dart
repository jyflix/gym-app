import '../../../core/format.dart';
import '../../../data/data.dart';

/// How many people are usually inside at the moment [t], from past days with
/// the same weekday.
int usualCrowd(GymState g, DateTime t) {
  final day = g.typicalWeek[t.weekday - 1];
  final here = day[t.hour];
  final next = t.hour == 23
      ? g.typicalWeek[t.weekday % 7].first
      : day[t.hour + 1];
  return (here + (next - here) * t.minute / 60).round();
}

/// What is usually taken by the time of [t], from the last [weeks] days with the
/// same weekday. The one in the middle, because a single yearly plan would pull
/// an average up.
int usualTakings(GymState g, DateTime t, {int weeks = 7}) {
  final sums = [
    for (var w = 1; w <= weeks; w++)
      g.revenue(
        DateTime(t.year, t.month, t.day - 7 * w),
        DateTime(t.year, t.month, t.day - 7 * w, t.hour, t.minute),
      ),
  ]..sort();
  return sums[sums.length ~/ 2];
}

/// Today's takings up to now.
int takenToday(GymState g, DateTime t) =>
    g.revenue(dayOf(t), DateTime(t.year, t.month, t.day + 1));
