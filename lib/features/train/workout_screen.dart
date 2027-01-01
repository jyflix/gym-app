import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'active_workout.dart';
import 'exercise_picker.dart';
import 'play/plan_row.dart';
import 'play/plan_sheet.dart';

/// The plan for one day of the programme, to look over and change before it
/// starts. Changes only count for today, the programme stays as it is.
class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key, this.day});

  /// Index of a day in the programme. The next one when left out.
  final int? day;

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

/// An exercise with a key of its own, so it keeps its place while dragging.
typedef _Entry = ({Key key, PlannedExercise item});

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
  final _scroll = ScrollController();
  late int? _day = widget.day;

  /// Today's version of each day that was looked at.
  final Map<(String program, int day), List<_Entry>> _plans = {};

  /// The one on screen.
  List<_Entry> _plan = [];

  /// The exercise someone is looking at. Its athlete moves.
  int _watched = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_look);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The top of the page belongs to the first exercise, the end to the last.
  void _look() {
    final count = _plan.length;
    final end = _scroll.position.maxScrollExtent;
    if (count < 2 || end <= 0) return;
    final at = (_scroll.offset / end * (count - 1)).round().clamp(0, count - 1);
    if (at != _watched) setState(() => _watched = at);
  }

  void _edit(void Function(List<_Entry> plan) change) =>
      setState(() => change(_plan));

  void _replace(Key key, PlannedExercise item) => _edit((plan) {
    final i = plan.indexWhere((e) => e.key == key);
    if (i >= 0) plan[i] = (key: key, item: item);
  });

  Future<void> _change(_Entry entry) async {
    final choice = await showPlanSheet(
      context,
      entry.item,
      onChanged: (item) => _replace(entry.key, item),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case PlanChoice.leaveOut:
        _edit((plan) => plan.removeWhere((e) => e.key == entry.key));
      case PlanChoice.swap:
        final e = await pickExercise(
          context,
          like: exerciseById(entry.item.exerciseId),
        );
        if (e == null || !mounted) return;
        _replace(entry.key, _planned(e, like: entry.item));
    }
  }

  Future<void> _add() async {
    final e = await pickExercise(context);
    if (e == null || !mounted) return;
    _edit((plan) => plan.add((key: UniqueKey(), item: _planned(e))));
  }

  PlannedExercise _planned(Exercise e, {PlannedExercise? like}) => plannedLike(
    ref.read(gymProvider),
    ref.read(sessionProvider).personId ?? '',
    e,
    like: like,
  );

  void _start(Program program, int day, {required bool isNext}) {
    ref
        .read(activeWorkoutProvider.notifier)
        .begin(
          name: program.days[day].name,
          plan: [for (final e in _plan) e.item],
          // A day out of turn doesn't move the programme on, so the day that
          // was up next is not lost.
          programId: isNext ? program.id : null,
        );
    context.push('/member/play');
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider.select((s) => s.personId)) ?? '';
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(me)));
    if (next == null) return const _NoProgramme();
    final program = next.program;
    final day = (_day ?? next.index).clamp(0, program.days.length - 1);
    final plan = _plans[(program.id, day)] ??= [
      for (final item in program.days[day].items)
        (key: UniqueKey(), item: item),
    ];
    _plan = plan;
    final today = ProgramDay(
      name: program.days[day].name,
      items: [for (final e in plan) e.item],
    );
    ref.watch(gymProvider.select((g) => g.workouts));
    final gym = ref.read(gymProvider);
    final running = ref.watch(activeWorkoutProvider.select((w) => w?.name));
    final gutter = KScreen.pagePadding(context);

    return KScreen(
      title: today.name,
      subtitle: plan.isEmpty
          ? 'Nothing planned'
          : '${Fmt.count(plan.length, 'exercise')}, about ${Fmt.minutes(today.minutes)}',
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: gutter.copyWith(top: 14),
          sliver: SliverReorderableList(
            itemCount: plan.length,
            onReorderStart: (_) => Haptics.fire(Haptic.medium),
            onReorderEnd: (_) => Haptics.fire(Haptic.light),
            onReorderItem: (from, to) => _edit((plan) {
              plan.insert(to, plan.removeAt(from));
            }),
            proxyDecorator: (child, _, lift) =>
                _Lifted(lift: lift, child: child),
            itemBuilder: (context, i) {
              final item = plan[i].item;
              return Padding(
                key: plan[i].key,
                padding: const EdgeInsets.only(bottom: 10),
                child: Reveal(
                  index: i + 2,
                  child: PlanRow(
                    item: item,
                    index: i,
                    last: gym.lastSets(me, item.exerciseId),
                    playing: i == _watched,
                    onOpen: () => context.push('/exercise/${item.exerciseId}'),
                    onChange: () => _change(plan[i]),
                  ),
                ),
              );
            },
          ),
        ),
        SliverPadding(
          padding: gutter.copyWith(top: 4),
          sliver: SliverToBoxAdapter(
            child: KButton(
              'Add an exercise',
              icon: Ph.plus,
              kind: KButtonKind.ghost,
              size: KButtonSize.medium,
              expand: true,
              onPressed: _add,
            ),
          ),
        ),
      ],
      bottom: running != null
          ? KButton(
              'Continue $running',
              icon: Ph.playFill,
              expand: true,
              onPressed: () => context.push('/member/play'),
            )
          : plan.isEmpty
          ? null
          : SlideToAct(
              'Slide to start',
              onFloor: false,
              onDone: () async {
                _start(program, day, isNext: day == next.index);
                return true;
              },
            ),
      children: [
        if (program.days.length > 1)
          Bleed(
            child: ChipBar<int>(
              options: [for (var i = 0; i < program.days.length; i++) i],
              value: day,
              padding: gutter,
              labelOf: (i) => program.days[i].name,
              onChanged: (i) => setState(() {
                _day = i;
                _watched = 0;
              }),
            ),
          ),
      ],
    );
  }
}

/// A row in the hand: a little bigger, with a shadow on the page below.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.lift, required this.child});

  final Animation<double> lift;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: lift,
    builder: (context, child) {
      final v = Curves.easeOut.transform(lift.value);
      return Transform.scale(
        scale: 1 + .03 * v,
        child: Stack(
          children: [
            Positioned.fill(
              bottom: 10,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Corner.card),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .24 * v),
                      blurRadius: 26 * v,
                      offset: Offset(0, 12 * v),
                    ),
                  ],
                ),
              ),
            ),
            child!,
          ],
        ),
      );
    },
    child: child,
  );
}

class _NoProgramme extends ConsumerWidget {
  const _NoProgramme();

  @override
  Widget build(BuildContext context, WidgetRef ref) => KScreen(
    title: 'Your workout',
    gap: 0,
    children: [
      EmptyState(
        title: 'No programme yet',
        body: 'Pick one that fits your week, and the next workout is always ready here.',
        action: 'Find a programme',
        onAction: () => context.push('/member/programs'),
      ),
      KButton(
        'Train without one',
        kind: KButtonKind.ghost,
        expand: true,
        onPressed: () {
          ref.read(activeWorkoutProvider.notifier).beginFree();
          context.push('/member/play');
        },
      ),
    ],
  );
}
