import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import 'exercise_facts.dart';

/// A member's own numbers for one exercise: the best set, where it is heading,
/// and what they did last time.
class MyProgress extends ConsumerWidget {
  const MyProgress(this.exercise, {super.key, required this.memberId});

  final Exercise exercise;
  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final best = gym.recordsOf(memberId)[exercise.id];
    final k = context.k;
    if (best == null) {
      return Section(
        title: 'Your progress',
        child: KCard(
          child: Text(
            'Nothing logged yet. Do it once and your best shows up here.',
            style: KType.body.tint(k.muted),
          ),
        ),
      );
    }

    final measure = _Measure.of(exercise, best.set);
    final trend = measure.trend(gym, memberId, exercise);
    return Section(
      title: 'Your progress',
      action: 'All records',
      onAction: () => context.push('/member/records'),
      child: KCard(
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Best set, ${_when(best.at)}',
              style: KType.caption.tint(k.muted),
            ),
            const V(3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(setText(best.set), style: KType.figure.tint(k.ink)),
            ),
            if (trend.length >= 3) ...[
              const V(Gap.md),
              Text(
                measure.story(trend),
                style: KType.caption.size(14).tint(k.muted),
              ),
              const V(Gap.sm),
              LineChart(
                values: [for (final (_, v) in trend) v],
                labels: [for (final (at, _) in trend) _short(at)],
                nameOf: (i) => Fmt.date(trend[i].$1),
                format: measure.format,
                height: 168,
                semanticLabel: measure.subject,
              ),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 13),
              child: ColoredBox(
                color: k.line,
                child: const SizedBox(height: 1),
              ),
            ),
            _LastTime(
              at: gym
                  .workoutsOf(memberId)
                  .firstWhere((w) => w.exerciseIds.contains(exercise.id))
                  .start,
              sets: gym.lastSets(memberId, exercise.id),
            ),
          ],
        ),
      ),
    );
  }
}

class _LastTime extends StatelessWidget {
  const _LastTime({required this.at, required this.sets});

  final DateTime at;
  final List<LoggedSet> sets;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Last time, ${_when(at)}', style: KType.caption.tint(k.muted)),
        const V(2),
        Text(setsText(sets), style: KType.strong.tint(k.ink)),
      ],
    );
  }
}

/// Several sets in one line: "70 kg for 6, 6 and 5", "12, 10 and 10 reps".
String setsText(List<LoggedSet> sets) {
  if (sets.isEmpty) return '';
  if (sets.length == 1) return setText(sets.single);
  final weights = {for (final s in sets) s.kg};
  if (weights.length > 1) return sets.map(setText).join(', ');
  final reps = listed(sets.map((s) => '${s.reps}'));
  if (exerciseById(sets.first.exerciseId).timed) return '$reps seconds';
  return weights.single == 0
      ? '$reps reps'
      : '${Fmt.kg(weights.single)} for $reps';
}

/// "Yesterday", "Mon 8 Mar".
String _when(DateTime at) => Fmt.day(
  at,
).replaceFirstMapped(RegExp('^(Today|Yesterday)'), (m) => m[0]!.toLowerCase());

/// "8 Mar".
String _short(DateTime at) => '${at.day} ${Fmt.shortMonth(at)}';

/// What counts as better for an exercise.
enum _Measure {
  weight('Your estimated best for a single rep'),
  reps('Your best set'),
  seconds('Your longest set');

  const _Measure(this.subject);

  final String subject;

  static _Measure of(Exercise e, LoggedSet best) => e.timed
      ? seconds
      : best.kg > 0
      ? weight
      : reps;

  String format(double v) => switch (this) {
    weight => '${v.round()} kg',
    reps => Fmt.count(v.round(), 'rep'),
    seconds => Fmt.clockTime(Duration(seconds: v.round())),
  };

  /// The best of every workout, oldest first. At most the last sixteen.
  List<(DateTime, double)> trend(GymState gym, String memberId, Exercise e) {
    final all = this == weight
        ? gym.strengthTrend(memberId, e.id)
        : [
            for (final w in gym.workoutsOf(memberId).reversed)
              if ([
                    for (final s in w.sets)
                      if (s.exerciseId == e.id) s.reps.toDouble(),
                  ]
                  case final reps when reps.isNotEmpty)
                (w.start, reps.reduce(math.max)),
          ];
    return all.length > 16 ? all.sublist(all.length - 16) : all;
  }

  /// What the chart says.
  String story(List<(DateTime, double)> trend) {
    final (since, first) = trend.first;
    final change = trend.last.$2.round() - first.round();
    final from = _short(since);
    if (change == 0) return '$subject is where it was on $from.';
    return '$subject is ${change > 0 ? 'up' : 'down'} '
        '${format(change.abs().toDouble())} since $from.';
  }
}
