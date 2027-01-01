import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/charts/charts.dart';
import '../../../core/core.dart';
import '../../../core/figure/body_map.dart';
import '../../../data/data.dart';

/// Is it working? Strength, volume, muscles and body weight, each with its
/// message in words.
class ProgressPane extends ConsumerWidget {
  const ProgressPane({super.key, required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(gymProvider.select((g) => g.workouts));
    final trains = ref.read(gymProvider).workoutsOf(who.id).isNotEmpty;
    if (!trains) {
      return KCard(
        child: EmptyState(
          title: 'No workouts yet',
          body:
              'Once ${who.firstName} logs a workout in the app, strength and volume show up here.',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.xl,
      children: [
        _Strength(who: who),
        _Volume(who: who),
        _Muscles(who: who),
        _BodyWeight(who: who),
      ],
    );
  }
}

/// Weighted exercises this member does most, for choosing a trend.
List<String> mainLifts(GymState g, String memberId, {int most = 6}) {
  final count = <String, int>{};
  for (final w in g.workoutsOf(memberId)) {
    for (final id in {
      for (final s in w.sets)
        if (s.kg > 0) s.exerciseId,
    }) {
      count[id] = (count[id] ?? 0) + 1;
    }
  }
  final ids = count.keys.toList()
    ..sort((a, b) {
      // The big barbell lifts tell most about strength.
      final bar = (exerciseById(b).isBarbell ? 1 : 0).compareTo(
        exerciseById(a).isBarbell ? 1 : 0,
      );
      return bar != 0 ? bar : count[b]!.compareTo(count[a]!);
    });
  return ids.take(most).toList();
}

class _Strength extends ConsumerStatefulWidget {
  const _Strength({required this.who});

  final Person who;

  @override
  ConsumerState<_Strength> createState() => _StrengthState();
}

class _StrengthState extends ConsumerState<_Strength> {
  String? _lift;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final lifts = mainLifts(gym, widget.who.id);
    if (lifts.isEmpty) return const SizedBox.shrink();
    final lift = lifts.contains(_lift) ? _lift! : lifts.first;
    final trend = gym.strengthTrend(widget.who.id, lift);
    return Section(
      title: 'Strength',
      child: KCard(
        padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (lifts.length > 1)
              // Chips run off the edges of the card, so it is clear that there
              // are more.
              ClipRect(
                child: ChipBar<String>(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  options: lifts,
                  value: lift,
                  labelOf: (id) => exerciseById(id).name,
                  onChanged: (id) => setState(() => _lift = id),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: Text(
                  exerciseById(lift).name,
                  style: KType.heading.tint(k.ink),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: _Trend(lift: lift, trend: trend),
            ),
          ],
        ),
      ),
    );
  }
}

/// The best single rep of one lift, and how it got there.
class _Trend extends StatelessWidget {
  const _Trend({required this.lift, required this.trend});

  final String lift;
  final List<(DateTime, double)> trend;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final best = trend.map((p) => p.$2).reduce(math.max);
    final change = trend.last.$2 - trend.first.$2;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            RollingNumber(
              best.round(),
              style: KType.figure.size(34).tint(k.ink),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 5, bottom: 4),
              child: Text('kg', style: KType.body.tint(k.muted)),
            ),
            const H(Gap.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Align(
                  alignment: Alignment.bottomRight,
                  child: trend.length < 2
                      ? Text(
                          'First logged ${Fmt.ago(trend.first.$1)}',
                          style: KType.caption.tint(k.muted),
                        )
                      : Delta(
                          change.round(),
                          text:
                              '${Fmt.kg(change.abs().round())} since ${Fmt.shortMonth(trend.first.$1)}',
                        ),
                ),
              ),
            ),
          ],
        ),
        Text(
          'Best for one rep, estimated from every set',
          style: KType.caption.tint(k.muted),
        ),
        const V(Gap.sm),
        LineChart(
          values: [for (final (_, v) in trend) v],
          labels: [for (final (at, _) in trend) _dayMonth(at)],
          nameOf: (i) => Fmt.date(trend[i].$1),
          format: (v) => Fmt.kg(v.round()),
          height: 178,
          semanticLabel: '${exerciseById(lift).name} over time',
        ),
      ],
    );
  }
}

String _dayMonth(DateTime d) => '${d.day} ${Fmt.shortMonth(d)}';

/// "5.9 t". One unit for the whole chart.
String _tonnes(double kilos) => '${Fmt.plain(kilos / 1000)} t';

class _Volume extends ConsumerWidget {
  const _Volume({required this.who});

  final Person who;

  static const _weeks = 8;

  /// Empty weeks before the first workout are left out, down to this many.
  static const _least = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final monday = weekOf(now());
    final weeks = [
      for (var i = _weeks - 1; i >= 0; i--)
        DateTime(monday.year, monday.month, monday.day - 7 * i),
    ];
    while (weeks.length > _least && gym.weekVolume(who.id, weeks.first) == 0) {
      weeks.removeAt(0);
    }
    final values = [for (final w in weeks) gym.weekVolume(who.id, w)];
    final last = weeks.length - 1;
    final past = [
      for (final v in values.take(last))
        if (v > 0) v,
    ];
    final usual = past.isEmpty
        ? 0.0
        : past.reduce((a, b) => a + b) / past.length;
    return Section(
      title: 'Weight moved',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${_tonnes(values.last)} this week so far'
              '${usual > 0 ? ', ${_tonnes(usual)} in a usual one' : ''}',
              style: KType.body.tint(k.ink),
            ),
            const V(Gap.sm),
            BarChart(
              values: values,
              labels: [for (final w in weeks) _dayMonth(w)],
              nameOf: (i) =>
                  i == last ? 'This week' : 'Week of ${_dayMonth(weeks[i])}',
              highlight: last,
              format: _tonnes,
              height: 158,
              semanticLabel: 'Weight moved per week',
            ),
          ],
        ),
      ),
    );
  }
}

/// Where the work went in the last two weeks. Tap a muscle to read it.
class _Muscles extends ConsumerStatefulWidget {
  const _Muscles({required this.who});

  final Person who;

  @override
  ConsumerState<_Muscles> createState() => _MusclesState();
}

class _MusclesState extends ConsumerState<_Muscles> {
  static const _days = 14;
  Muscle? _muscle;

  /// "Chest and quads got most of the work. Calves got none."
  String _summary(Map<Muscle, double> heat) {
    if (heat.isEmpty) return 'No workouts in the last two weeks.';
    final order = heat.keys.toList()
      ..sort((a, b) => heat[b]!.compareTo(heat[a]!));
    final most = order.take(2).map((m) => m.label.toLowerCase()).toList();
    final none = [
      for (final m in Muscle.values)
        if ((heat[m] ?? 0) == 0) m.label.toLowerCase(),
    ];
    final head =
        '${most.join(' and ').replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase())} got most of the work.';
    if (none.isEmpty) return '$head Nothing was left out.';
    return '$head Nothing for ${none.take(3).join(', ')}${none.length > 3 ? ' and ${none.length - 3} more' : ''}.';
  }

  String _reading(Muscle m, Map<Muscle, double> heat) => switch (heat[m] ?? 0) {
    0 => '${m.label}: no sets in two weeks',
    < .25 => '${m.label}: a little work',
    < .6 => '${m.label}: a fair share',
    < 1 => '${m.label}: a lot of work',
    _ => '${m.label}: as much as it can use',
  };

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.workouts));
    final heat = ref.read(gymProvider).muscleHeat(widget.who.id, days: _days);
    final muscle = _muscle;
    return Section(
      title: 'Last two weeks',
      child: KCard(
        child: Column(
          children: [
            BodyMapPair(
              heat: heat,
              height: 256,
              selected: muscle,
              onTap: (m) => setState(() => _muscle = m == _muscle ? null : m),
            ),
            const V(Gap.md),
            AnimatedSwitcher(
              duration: Motion.base,
              child: Text(
                muscle == null ? _summary(heat) : _reading(muscle, heat),
                key: ValueKey(muscle),
                textAlign: TextAlign.center,
                style: KType.body.tint(k.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BodyWeight extends ConsumerWidget {
  const _BodyWeight({required this.who});

  final Person who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.body));
    final target = ref.watch(
      gymProvider.select((g) => g.profileOf(who.id).targetKg),
    );
    final log = ref.read(gymProvider).bodyOf(who.id);
    if (log.isEmpty) return const SizedBox.shrink();
    final now = log.last.kg;
    final away = now - target;
    return Section(
      title: 'Body weight',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${Fmt.kg(now)} now, ${away.abs() < .5 ? 'right on the target' : '${Fmt.kg(away.abs())} ${away > 0 ? 'above' : 'below'} the target'}',
              style: KType.body.tint(k.ink),
            ),
            const V(Gap.sm),
            LineChart(
              values: [for (final b in log) b.kg],
              labels: [for (final b in log) _dayMonth(b.on)],
              nameOf: (i) => Fmt.date(log[i].on),
              format: Fmt.kg,
              goal: away.abs() > 14 ? null : target,
              goalLabel: 'Target',
              height: 158,
              semanticLabel: 'Body weight over time',
            ),
          ],
        ),
      ),
    );
  }
}
