import 'dart:math' as math;

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Sets per muscle in these days. Muscles that only help count half.
Map<Muscle, double> _setsPerMuscle(Iterable<ProgramDay> days) {
  final sets = <Muscle, double>{};
  for (final day in days) {
    for (final item in day.items) {
      final e = exerciseById(item.exerciseId);
      for (final m in e.primary) {
        sets[m] = (sets[m] ?? 0) + item.sets;
      }
      for (final m in e.secondary) {
        sets[m] = (sets[m] ?? 0) + item.sets * .5;
      }
    }
  }
  return sets;
}

/// How much a week with these days trains every muscle, 0 to 1. Twelve hard
/// sets fill one up, the same as on the member's own muscle map.
Map<Muscle, double> weekHeat(Iterable<ProgramDay> days) => {
  for (final MapEntry(:key, :value) in _setsPerMuscle(days).entries)
    key: math.min(1, value / 12),
};

/// The same for a single day, where six sets are plenty.
Map<Muscle, double> dayHeat(ProgramDay day) => {
  for (final MapEntry(:key, :value) in _setsPerMuscle([day]).entries)
    key: math.min(1, value / 6),
};

/// "4 × 6 at 72.5 kg", "3 × 10", "3 × 30 seconds".
String plannedText(PlannedExercise item) {
  final count = '${item.sets} × ${item.reps}';
  if (exerciseById(item.exerciseId).timed) return '$count seconds';
  return item.kg == 0 ? count : '$count at ${Fmt.kg(item.kg)}';
}

/// "5 exercises, about 40 min".
String dayText(ProgramDay day) => day.items.isEmpty
    ? 'Nothing planned'
    : '${Fmt.count(day.items.length, 'exercise')}, '
          'about ${Fmt.minutes(day.minutes)}';

extension ProgramFacts on Program {
  /// "3 days a week for 8 weeks".
  String get commitment =>
      '${Fmt.count(days.length, 'day')} a week for ${Fmt.count(weeks, 'week')}';

  /// "40 to 55 min a day".
  String get dayLength {
    final minutes = [for (final d in days) d.minutes];
    if (minutes.isEmpty) return '';
    final least = minutes.reduce(math.min);
    final most = minutes.reduce(math.max);
    return least == most
        ? '${Fmt.minutes(least)} a day'
        : '$least to ${Fmt.minutes(most)} a day';
  }

  /// "Build muscle, intermediate".
  String get purpose => '${goal.label}, ${level.short.toLowerCase()}';
}

/// A programme someone could follow, and why it suits them.
typedef Suggestion = ({Program program, String? why});

/// What [memberId] could follow instead of their current programme, the best
/// fit first.
List<Suggestion> suggestionsFor(GymState gym, String memberId) {
  final me = gym.profileOf(memberId);
  final current = gym.programOf(memberId)?.id;
  int score(Program p) =>
      (p.forMember == memberId ? 20 : 0) +
      (p.goal == me.goal ? 6 : 0) -
      2 * (p.level.index - me.level.index).abs();
  String? why(Program p) => p.forMember == memberId
      ? 'Written for you'
      : p.goal == me.goal
      ? 'Fits your goal'
      : p.level == me.level
      ? 'Fits your level'
      : null;
  final all = [
    for (final p in gym.programsFor(memberId))
      if (p.id != current && p.days.any((d) => d.items.isNotEmpty)) p,
  ];
  final order = {for (final (i, p) in all.indexed) p.id: i};
  all.sort((a, b) {
    final d = score(b) - score(a);
    return d != 0 ? d : order[a.id]! - order[b.id]!;
  });
  return [for (final p in all) (program: p, why: why(p))];
}
