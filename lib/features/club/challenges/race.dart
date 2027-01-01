import '../../../core/format.dart';
import '../../../data/data.dart';

/// How a challenge has gone so far, day by day, so it can be watched again.
class Race {
  const Race({required this.days, required this.people, required this.scores});

  /// Every day from the start until today, or until the end.
  final List<DateTime> days;
  final List<Person> people;

  /// What each person had at the end of each day.
  final Map<String, List<int>> scores;

  /// How many days there are to watch by now.
  static int daysOf(Challenge c) {
    final last = now().isBefore(c.end) ? now() : c.end;
    return daysBetween(c.start, last).clamp(0, 400) + 1;
  }

  factory Race.of(GymState g, Challenge c) {
    final first = dayOf(c.start);
    final count = daysOf(c);
    final ids = c.joined.toSet();
    final gains = {for (final id in ids) id: List.filled(count, 0.0)};

    void add(String id, DateTime at, double amount) {
      if (!ids.contains(id) || at.isBefore(c.start) || !at.isBefore(c.end)) {
        return;
      }
      final day = daysBetween(first, at);
      if (day >= 0 && day < count) gains[id]![day] += amount;
    }

    switch (c.metric) {
      case ChallengeMetric.visits:
        final seen = <(String, DateTime)>{};
        for (final v in g.visits) {
          if (seen.add((v.personId, dayOf(v.inAt)))) add(v.personId, v.inAt, 1);
        }
      case ChallengeMetric.volume:
        for (final w in g.workouts) {
          add(w.memberId, w.start, w.volume);
        }
      case ChallengeMetric.minutes:
        for (final w in g.workouts) {
          add(w.memberId, w.start, w.minutes.toDouble());
        }
      case ChallengeMetric.classes:
        for (final s in g.sessions) {
          for (final id in s.attended) {
            add(id, s.start, 1);
          }
        }
    }
    return Race(
      days: [
        for (var i = 0; i < count; i++)
          DateTime(first.year, first.month, first.day + i),
      ],
      people: [for (final id in ids) g.person(id)],
      scores: {
        for (final MapEntry(key: id, value: daily) in gains.entries)
          id: () {
            var sum = 0.0;
            return [for (final v in daily) (sum += v).round()];
          }(),
      },
    );
  }

  /// Everyone at the end of day [i], best first.
  List<({Person person, int score})> at(int i) =>
      [for (final p in people) (person: p, score: scores[p.id]![i])]
        ..sort((a, b) {
          final by = b.score.compareTo(a.score);
          return by != 0 ? by : a.person.name.compareTo(b.person.name);
        });
}
