import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/body_map.dart';
import '../../data/data.dart';
import 'progress_numbers.dart';
import 'records_screen.dart';
import 'words.dart';

/// One workout from the past. The muscles light up in the order they were
/// trained.
class WorkoutScreen extends ConsumerWidget {
  const WorkoutScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(
      gymProvider.select(
        (g) => g.workouts.where((w) => w.id == id).firstOrNull,
      ),
    );
    final me = ref.watch(sessionProvider.select((s) => s.personId));
    if (w == null || w.memberId != me) {
      return KScreen(
        title: 'Workout',
        children: [
          EmptyState(
            title: 'This one is gone',
            body: 'It may have been removed. The others are still there.',
            action: 'Show all workouts',
            onAction: () => context.pushReplacement('/member/history'),
          ),
        ],
      );
    }
    // The time before: the last workout with the same name.
    final mine = ref.read(gymProvider).workoutsOf(w.memberId);
    final before = mine
        .where((o) => o.name == w.name && o.start.isBefore(w.start))
        .firstOrNull;
    return KScreen(
      title: w.name,
      subtitle:
          '${Fmt.weekday(w.start)} ${w.start.day} '
          '${Fmt.month(w.start)}, ${Fmt.time(w.start)}',
      hero: _Replay(workout: w),
      children: [
        _Verdict(workout: w, before: before),
        Section(
          title: 'Exercises',
          child: KGroup(
            children: [
              for (final id in w.exerciseIds)
                _ExerciseRow(
                  exercise: exerciseById(id),
                  sets: [
                    for (final s in w.sets)
                      if (s.exerciseId == id) s,
                  ],
                  before: [
                    for (final s in before?.sets ?? const <LoggedSet>[])
                      if (s.exerciseId == id) s,
                  ],
                  onTap: () {
                    final lift = ref
                        .read(gymProvider)
                        .liftsOf(w.memberId)
                        .where((l) => l.exercise.id == id)
                        .firstOrNull;
                    if (lift != null) {
                      showLift(context, memberId: w.memberId, lift: lift);
                    }
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The athlete on the floor. Plays the workout back, one exercise at a time,
/// then answers taps on a muscle.
class _Replay extends StatefulWidget {
  const _Replay({required this.workout});

  final WorkoutLog workout;

  @override
  State<_Replay> createState() => _ReplayState();
}

class _ReplayState extends State<_Replay> {
  static const _beat = Duration(milliseconds: 620);

  late final List<String> _ids = widget.workout.exerciseIds;

  /// How many exercises have been played so far.
  int _played = 0;
  Muscle? _muscle;
  Timer? _timer;
  bool _started = false;

  bool get _done => _played >= _ids.length;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _played = _ids.length;
    } else {
      _timer = Timer(const Duration(milliseconds: 420), _next);
    }
  }

  void _next() {
    if (!mounted) return;
    setState(() => _played++);
    if (!_done) _timer = Timer(_beat, _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Work per muscle after the first [count] exercises, 0 to 1 by the end.
  Map<Muscle, double> _heat(int count) {
    Map<Muscle, double> sum(Iterable<String> ids) {
      final out = <Muscle, double>{};
      for (final s in widget.workout.sets) {
        if (!ids.contains(s.exerciseId)) continue;
        final e = exerciseById(s.exerciseId);
        for (final m in e.primary) {
          out[m] = (out[m] ?? 0) + 1;
        }
        for (final m in e.secondary) {
          out[m] = (out[m] ?? 0) + .4;
        }
      }
      return out;
    }

    final most = sum(_ids).values.fold(1.0, (a, b) => a > b ? a : b);
    return {
      for (final e in sum(_ids.take(count)).entries) e.key: e.value / most,
    };
  }

  /// What is going on, and a hint once it is over.
  (String, String) get _caption {
    final muscle = _muscle;
    if (muscle != null) {
      final by = [
        for (final id in _ids)
          if (exerciseById(id) case final e
              when e.primary.contains(muscle) || e.secondary.contains(muscle))
            e.name.toLowerCase(),
      ];
      return by.isEmpty
          ? (muscle.label, 'had the day off')
          : (muscle.label, by.join(', '));
    }
    if (_played == 0) return ('', '');
    if (!_done) return (exerciseById(_ids[_played - 1]).name, '');
    final heat = _heat(_ids.length).entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final top = heat
        .take(2)
        .map((e) => e.key.label.toLowerCase())
        .join(' and ');
    return ('Mostly $top', 'Tap a muscle to see why');
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final w = widget.workout;
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: BodyMapPair(
                  heat: _heat(_played),
                  height: 246,
                  onFloor: true,
                  selected: _muscle,
                  onTap: (m) => setState(() {
                    _timer?.cancel();
                    _played = _ids.length;
                    _muscle = m == _muscle ? null : m;
                  }),
                ),
              ),
              const H(Gap.lg),
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Hero(
                      tag: 'workout ${w.id}',
                      child: PlateDisc(
                        plate: k.plate,
                        size: 104,
                        detail: PlateDetail.simple,
                        child: _Load(volume: w.volume),
                      ),
                    ),
                    const V(18),
                    _Line(Ph.timerFill, Fmt.minutes(w.minutes)),
                    const V(10),
                    _Line(Ph.stackFill, Fmt.count(w.sets.length, 'set')),
                    if (w.records > 0) ...[
                      const V(10),
                      _Line(Ph.medalFill, Fmt.count(w.records, 'record')),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const V(Gap.md),
          SizedBox(
            height: MediaQuery.textScalerOf(context).scale(42),
            child: AnimatedSwitcher(
              duration: Motion.base,
              reverseDuration: const Duration(milliseconds: 90),
              child: Column(
                key: ValueKey(_caption),
                children: [
                  Text(
                    _caption.$1,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.label.tint(k.onFloor),
                  ),
                  const V(2),
                  Text(
                    _caption.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.tint(k.onFloorMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kilos on the plate, short enough to fit.
class _Load extends StatelessWidget {
  const _Load({required this.volume});

  final double volume;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final tonnes = volume >= 1000;
    if (volume == 0) {
      return Icon(Ph.personArmsSpreadFill, size: 34, color: k.plate.onFill);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RollingNumber(
          tonnes ? volume / 1000 : volume,
          format: (v) => tonnes ? v.toStringAsFixed(1) : '${v.round()}',
          style: KType.figure.size(26).tint(k.plate.onFill),
        ),
        Text(
          tonnes ? 'tonnes' : 'kilos',
          textScaler: TextScaler.noScaling,
          style: KType.micro.tint(k.plate.onFill),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Row(
      children: [
        Icon(icon, size: 18, color: k.floorAccent),
        const H(Gap.sm),
        Expanded(child: Text(text, style: KType.label.tint(k.onFloor))),
      ],
    );
  }
}

/// How it compares with the time before, and how it felt.
class _Verdict extends StatelessWidget {
  const _Verdict({required this.workout, required this.before});

  final WorkoutLog workout;
  final WorkoutLog? before;

  static int _count(WorkoutLog w, {required bool timed}) => w.sets
      .where((s) => exerciseById(s.exerciseId).timed == timed)
      .fold(0, (n, s) => n + s.reps);

  /// Kilos first. Without weights it is the reps that count, then the time.
  String _compared(WorkoutLog past) {
    final day = whole(Fmt.date(past.start));
    int more(num Function(WorkoutLog w) of) => (of(workout) - of(past)).round();
    for (final (n, words) in [
      (more((w) => w.volume), (int n) => '${Fmt.number(n)} kg'),
      (more((w) => _count(w, timed: false)), (int n) => Fmt.count(n, 'rep')),
      (
        more((w) => _count(w, timed: true)),
        (int n) =>
            n < 60 ? Fmt.count(n, 'second') : Fmt.minutes((n / 60).round()),
      ),
    ]) {
      if (n == 0) continue;
      return '${words(n.abs())} ${n > 0 ? 'more' : 'less'} than the time '
          'before, on $day.';
    }
    return 'Exactly as much as on $day.';
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final past = before;
    // Nobody has to say how it felt.
    final felt = workout.feel.clamp(0, 5);
    return KCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (felt > 0) ...[
            Icon(
              switch (felt) {
                1 => Ph.smileyXEyesFill,
                2 => Ph.smileyNervousFill,
                3 => Ph.smileyMehFill,
                4 => Ph.smileyFill,
                _ => Ph.smileyWinkFill,
              },
              size: 40,
              color: k.accentInk,
            ),
            const H(14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (felt > 0) ...[
                  Text(
                    'Felt ${feelWord(felt)}',
                    style: KType.heading.tint(k.ink),
                  ),
                  const V(3),
                ],
                Text(
                  past == null
                      ? 'The first time you did this one.'
                      : _compared(past),
                  style: KType.body.tint(k.muted),
                ),
                if (workout.note.isNotEmpty) ...[
                  const V(Gap.sm),
                  Text(workout.note, style: KType.body.tint(k.ink)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The sets of one exercise, and what changed since the time before.
class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({
    required this.exercise,
    required this.sets,
    required this.before,
    required this.onTap,
  });

  final Exercise exercise;
  final List<LoggedSet> sets;
  final List<LoggedSet> before;
  final VoidCallback onTap;

  static LoggedSet _top(List<LoggedSet> sets) =>
      sets.reduce((a, b) => beats(b, a) ? b : a);

  String _short(LoggedSet s) => s.kg > 0
      ? '${Fmt.plain(s.kg)} × ${s.reps}'
      : exercise.timed
      ? '${s.reps} s'
      : '${s.reps}';

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    String? change;
    num by = 0;
    if (before.isNotEmpty) {
      final a = _top(before);
      final b = _top(sets);
      final max = maxDecides(a, b);
      by = max
          ? b.oneRepMax - a.oneRepMax
          : b.kg != a.kg
          ? b.kg - a.kg
          : b.reps - a.reps;
      final sign = by > 0 ? '+' : '−';
      change = by == 0
          ? 'Same as before'
          : max
          ? '$sign${Fmt.kg(by.abs())} max'
          : b.kg != a.kg
          ? '$sign${Fmt.kg(by.abs())}'
          : exercise.timed
          ? '$sign${by.abs()} s'
          : '$sign${Fmt.count(by.abs().toInt(), 'rep')}';
    }
    return Pressable(
      onTap: onTap,
      scale: .985,
      hint: 'Shows how this lift developed',
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.lg, 14, Gap.lg, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(exercise.name, style: KType.strong.tint(k.ink)),
                ),
                if (change != null) ...[
                  const H(Gap.sm),
                  Delta(by, text: change),
                ],
              ],
            ),
            const V(9),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final s in sets)
                  _SetChip(text: _short(s), record: s.record),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SetChip extends StatelessWidget {
  const _SetChip({required this.text, required this.record});

  final String text;
  final bool record;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: record ? '$text, a record' : text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: record ? k.accent : k.sunken,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (record) ...[
              Icon(Ph.medalFill, size: 14, color: k.onAccent),
              const H(5),
            ],
            Text(
              text,
              style: KType.label
                  .size(13.5)
                  .tabular
                  .tint(record ? k.onAccent : k.ink),
            ),
          ],
        ),
      ),
    );
  }
}
