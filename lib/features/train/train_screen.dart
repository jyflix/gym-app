import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../app/new_day.dart';
import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../core/figure/body_map.dart';
import '../../core/figure/exercise_figure.dart';
import '../../data/data.dart';
import 'active_workout.dart';
import 'plates/program_bar.dart';
import 'play/floor_button.dart';
import 'play/running_bar.dart';
import 'play/telling_pose.dart';

/// What my training is like: the programme and how far along it is, which
/// muscles it reaches, and what was done lately.
class TrainScreen extends ConsumerStatefulWidget {
  const TrainScreen({super.key});

  @override
  ConsumerState<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends ConsumerState<TrainScreen> with NewDay {
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(me)));
    final over = ref.watch(gymProvider.select((g) => _isOver(g, me)));
    return KScreen(
      title: next?.program.name ?? 'Training',
      subtitle: next == null
          ? 'No programme yet.'
          : over
          ? '${next.program.weeks == 1 ? 'The week is' : 'All ${next.program.weeks} weeks'} done. What a run.'
          : 'Week ${next.week} of ${next.program.weeks}',
      leading: const MeButton(),
      actions: [bell(context, ref)],
      floorSeed: 5,
      hero: _Programme(memberId: me),
      children: [
        _Muscles(memberId: me),
        if (ref.watch(gymProvider.select((g) => _Volume.hasAny(g, me))))
          _Volume(memberId: me),
        _Recent(memberId: me),
        _Tools(planned: next != null),
      ],
    );
  }
}

/// Every workout of the programme is done.
bool _isOver(GymState g, String memberId) {
  final p = g.programOf(memberId);
  return p != null &&
      (g.assignments[memberId]?.done ?? 0) >= p.weeks * p.days.length;
}

/// The programme on its bar, and the next day ready to start.
class _Programme extends ConsumerWidget {
  const _Programme({required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(memberId)));
    final done = ref.watch(
      gymProvider.select((g) => g.assignments[memberId]?.done ?? 0),
    );
    final running = ref.watch(activeWorkoutProvider.select((w) => w != null));
    final over = ref.watch(gymProvider.select((g) => _isOver(g, memberId)));
    return Padding(
      padding: KScreen.pagePadding(context).copyWith(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SmoothSize(
            child: running
                ? const Padding(
                    padding: EdgeInsets.only(bottom: 22),
                    child: RunningBar(),
                  )
                : const SizedBox(width: double.infinity),
          ),
          if (next == null)
            const _NoProgramme()
          else ...[
            ProgramBar(
              days: next.program.days.length,
              weeks: next.program.weeks,
              done: done,
            ),
            const V(22),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        next.day.name,
                        style: KType.title.size(25).tint(k.onFloor),
                      ),
                      const V(3),
                      Text(
                        '${Fmt.count(next.day.items.length, 'exercise')}, about ${Fmt.minutes(next.day.minutes)}',
                        style: KType.body.tint(k.onFloorMuted),
                      ),
                    ],
                  ),
                ),
                Pressable(
                  onTap: () => context.push('/member/workout'),
                  scale: .94,
                  radius: 12,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                    child: Row(
                      children: [
                        Text(
                          'See plan',
                          style: KType.label.tint(k.floorAccent),
                        ),
                        const H(3),
                        Icon(Ph.caretRight, size: 13, color: k.floorAccent),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (!running) ...[
              const V(Gap.lg),
              if (over) ...[
                KButton(
                  'Pick the next programme',
                  kind: KButtonKind.floor,
                  expand: true,
                  onPressed: () => context.push('/member/programs'),
                ),
                const V(Gap.sm),
                FloorButton(
                  'Go round again',
                  onTap: () {
                    // The weeks count from the start again.
                    final again = attempt(
                      context,
                      ref.read(gymProvider.notifier).restartProgram,
                    );
                    if (again) context.push('/member/play');
                  },
                ),
              ] else
                KButton(
                  'Start ${next.day.name}',
                  icon: Ph.playFill,
                  kind: KButtonKind.floor,
                  expand: true,
                  haptic: Haptic.medium,
                  onPressed: () => context.push('/member/play'),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _NoProgramme extends ConsumerWidget {
  const _NoProgramme();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(activeWorkoutProvider.select((w) => w != null));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ExerciseFigure('walk', height: 170),
        const V(18),
        KButton(
          'Find a programme',
          kind: KButtonKind.floor,
          expand: true,
          onPressed: () => context.push('/member/programs'),
        ),
        if (!running) ...[
          const V(Gap.sm),
          FloorButton(
            'Train without one',
            onTap: () => _trainFreely(context, ref),
          ),
        ],
      ],
    );
  }
}

/// Starts a workout without a plan.
void _trainFreely(BuildContext context, WidgetRef ref) {
  ref.read(activeWorkoutProvider.notifier).beginFree();
  context.push('/member/play');
}

/// Which muscles had work in the last seven days. Tap one to train it.
class _Muscles extends ConsumerStatefulWidget {
  const _Muscles({required this.memberId});

  final String memberId;

  @override
  ConsumerState<_Muscles> createState() => _MusclesState();
}

class _MusclesState extends ConsumerState<_Muscles> {
  BodySide _side = BodySide.front;

  /// Big muscles worth a word when they had nothing to do.
  static const _big = [
    Muscle.chest,
    Muscle.lats,
    Muscle.shoulders,
    Muscle.quads,
    Muscle.hamstrings,
    Muscle.glutes,
    Muscle.abs,
  ];

  static String _list(Iterable<Muscle> muscles) {
    final names = [for (final m in muscles) m.label.toLowerCase()];
    final text = names.length < 2
        ? names.join()
        : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
    return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.workouts));
    final heat = ref.read(gymProvider).muscleHeat(widget.memberId);
    final worked = heat.keys.where((m) => heat[m]! >= .3).toList()
      ..sort((a, b) => heat[b]!.compareTo(heat[a]!));
    final fresh = _big.where((m) => (heat[m] ?? 0) < .1);

    Widget words(String title, String text) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: KType.caption.tint(k.muted)),
        const V(2),
        Text(text, style: KType.heading.tint(k.ink)),
      ],
    );

    return Section(
      title: 'Last 7 days',
      child: KCard(
        padding: const EdgeInsets.fromLTRB(Gap.md, 20, Gap.lg, Gap.lg),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: BodyMap(
                heat: heat,
                side: _side,
                height: 270,
                onTap: (m) => context.push('/member/library?muscle=${m.name}'),
              ),
            ),
            const H(Gap.md),
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (worked.isEmpty)
                    words('Worked hard', 'Nothing yet')
                  else
                    words('Worked hard', _list(worked.take(3))),
                  const V(Gap.lg),
                  if (fresh.isEmpty)
                    words('Still fresh', 'Nothing, you got them all')
                  else
                    words('Still fresh', _list(fresh.take(3))),
                  const V(Gap.xl),
                  KSegmented(
                    options: BodySide.values,
                    value: _side,
                    height: 44,
                    labelOf: (s) => s == BodySide.front ? 'Front' : 'Back',
                    onChanged: (s) => setState(() => _side = s),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kilos lifted this week against the weeks before.
class _Volume extends ConsumerWidget {
  const _Volume({required this.memberId});

  final String memberId;

  static const _weeks = 6;

  /// The Mondays of the last weeks, oldest first.
  static List<DateTime> get _mondays {
    final monday = weekOf(now());
    return [
      for (var i = _weeks - 1; i >= 0; i--)
        DateTime(monday.year, monday.month, monday.day - i * 7),
    ];
  }

  static List<double> _kilos(GymState g, String memberId) => [
    for (final d in _mondays) g.weekVolume(memberId, d),
  ];

  static bool hasAny(GymState g, String memberId) =>
      _kilos(g, memberId).any((v) => v > 0);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.workouts));
    final kilos = _kilos(ref.read(gymProvider), memberId);
    final weeks = _mondays;
    final latest = kilos.last;
    final before = kilos[_weeks - 2];
    String day(int i) => '${weeks[i].day} ${Fmt.shortMonth(weeks[i])}';
    return Section(
      title: 'Kilos lifted',
      action: 'Progress',
      onAction: () => context.push('/member/progress'),
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: latest == 0
                        ? 'Nothing yet this week'
                        : '${_kg(latest)} this week',
                    style: KType.strong.tint(k.ink),
                  ),
                  TextSpan(
                    text: latest > before
                        ? ', up from ${_kg(before)}'
                        : ', ${_kg(before)} last week',
                  ),
                ],
              ),
              style: KType.body.tint(k.muted),
            ),
            const V(Gap.md),
            BarChart(
              values: kilos,
              labels: [
                for (var i = 0; i < _weeks; i++)
                  i == _weeks - 1 ? 'Now' : day(i),
              ],
              nameOf: (i) =>
                  i == _weeks - 1 ? 'This week' : 'Week of ${day(i)}',
              highlight: _weeks - 1,
              format: (v) =>
                  v < 1000 ? '${v.round()} kg' : '${Fmt.plain(v / 1000)} t',
              height: 150,
              semanticLabel: 'Kilos lifted per week',
            ),
          ],
        ),
      ),
    );
  }

  static String _kg(double v) => '${Fmt.number(v.round())} kg';
}

/// The last few workouts.
class _Recent extends ConsumerWidget {
  const _Recent({required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.workouts));
    final logs = ref.read(gymProvider).workoutsOf(memberId);
    final narrow = MediaQuery.sizeOf(context).width < 350;
    if (logs.isEmpty) {
      return Section(
        title: 'Recent workouts',
        child: KCard(
          child: Text(
            'Your first workout will show up here.',
            style: KType.body.tint(k.muted),
          ),
        ),
      );
    }
    return Section(
      title: 'Recent workouts',
      action: 'All',
      onAction: () => context.push('/member/history'),
      child: KGroup(
        indent: 84,
        children: [
          for (final w in logs.take(3))
            KRow(
              title: w.name,
              subtitle:
                  '${Fmt.day(w.start)}, ${w.volume > 0 ? '${Fmt.number(w.volume.round())} kg' : Fmt.minutes(w.minutes)}',
              leading: TellingPose(
                exerciseById(w.sets.firstOrNull?.exerciseId ?? '').motion,
                size: 52,
              ),
              trailing: w.records == 0 || narrow
                  ? null
                  : StatusTag(
                      Fmt.count(w.records, 'best', 'bests'),
                      tone: Tone.accent,
                      icon: Ph.trendUp,
                    ),
              showCaret: true,
              onTap: () => context.push('/member/history/${w.id}'),
            ),
        ],
      ),
    );
  }
}

/// Everything else around training.
class _Tools extends ConsumerWidget {
  const _Tools({required this.planned});

  /// Follows a programme. Without one, free training is offered at the top.
  final bool planned;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(activeWorkoutProvider.select((w) => w != null));
    Widget row(IconData icon, String title, String text, VoidCallback onTap) =>
        KRow(
          title: title,
          subtitle: text,
          leading: IconWell(icon, tone: Tone.accent),
          onTap: onTap,
        );
    return KGroup(
      indent: 70,
      children: [
        row(
          Ph.personSimpleTaiChiFill,
          'Exercises',
          'See how every one is done',
          () => context.push('/member/library'),
        ),
        row(
          Ph.clipboardTextFill,
          'Programmes',
          'Change yours or find the next one',
          () => context.push('/member/programs'),
        ),
        row(
          Ph.barbellFill,
          'Plate calculator',
          'What goes on each side of the bar',
          () => context.push('/member/plates'),
        ),
        if (planned && !running)
          row(
            Ph.shuffleFill,
            'Free training',
            'No plan, add exercises as you go',
            () => _trainFreely(context, ref),
          ),
      ],
    );
  }
}
