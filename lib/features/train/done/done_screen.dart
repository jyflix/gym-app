import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/actions.dart';
import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../data/data.dart';
import '../active_workout.dart';
import '../plates/program_bar.dart';
import '../play/night.dart';
import '../play/smooth_size.dart';
import 'award_plates.dart';
import 'comparison.dart';
import 'feel_picker.dart';
import 'landing.dart';
import 'level_ring.dart';
import 'save_workout.dart';

/// The reward after a workout. One fact lands after another, and at the end
/// there is one question. Leaving in any way saves the workout.
class DoneScreen extends ConsumerStatefulWidget {
  const DoneScreen({super.key});

  @override
  ConsumerState<DoneScreen> createState() => _DoneScreenState();
}

class _DoneScreenState extends ConsumerState<DoneScreen> {
  final _scroll = ScrollController();
  final _note = TextEditingController();
  final _athlete = GlobalKey();
  Timer? _next;

  // Kept here, because the workout is gone from the store once it is saved.
  ActiveWorkout? _workout;
  late final WorkoutResult _result;
  late final int _xp;
  late final Map<String, Record> _before;

  /// Set when this was the last workout of a week in the programme.
  ({Program program, int done})? _week;

  /// How many facts have landed.
  int _shown = 0;
  int? _feel;
  bool _writing = false;
  bool _saved = false;
  bool _touched = false;

  @override
  void initState() {
    super.initState();
    final w = ref.read(activeWorkoutProvider);
    final me = ref.read(sessionProvider).personId;
    if (w == null || w.end == null || w.log.isEmpty || me == null) return;
    final gym = ref.read(gymProvider);
    _workout = w;
    _xp = gym.profileOf(me).xp;
    _before = gym.recordsOf(me);
    final program = gym.program(w.programId);
    final done = (gym.assignments[me]?.done ?? 0) + 1;
    if (program != null && done % program.days.length == 0) {
      _week = (program: program, done: done);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _result = previewWorkout(ref, w);
      if (Motion.reduced(context)) {
        setState(() => _shown = _facts.length);
      } else {
        _next = Timer(_facts.first.$1, _land);
      }
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    _scroll.dispose();
    _note.dispose();
    super.dispose();
  }

  void _land() {
    if (!mounted) return;
    setState(() => _shown++);
    if (_shown == 1) {
      final athlete = _athlete.currentContext;
      if (athlete != null) ChalkLayer.clapFrom(athlete, power: 2);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _follow());
    if (_shown < _facts.length) _next = Timer(_facts[_shown].$1, _land);
  }

  /// Keeps the newest fact in view, until a finger takes over.
  void _follow() {
    if (!mounted || _touched || !_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    if (end <= _scroll.offset) return;
    _scroll.animateTo(end, duration: Motion.slow, curve: Motion.move);
  }

  /// Opens the note and brings all of it into view.
  void _write() {
    setState(() => _writing = true);
    _next?.cancel();
    _next = Timer(Motion.slow, () {
      _touched = false;
      _follow();
    });
  }

  bool _save() {
    final w = _workout;
    if (_saved || w == null) return true;
    final ok = attempt(
      context,
      () => saveWorkout(
        ref.read(gymProvider.notifier),
        w,
        feel: _feel ?? 3,
        note: _note.text,
      ),
      done: 'Workout saved',
    );
    if (ok) {
      _saved = true;
      ref.read(activeWorkoutProvider.notifier).drop();
    }
    return ok;
  }

  void _leave() {
    if (_save()) context.go('/member/today');
  }

  /// What to show, with the pause before it.
  late final List<(Duration, Widget Function(BuildContext))> _facts = [
    (const Duration(milliseconds: 520), _headline),
    (const Duration(milliseconds: 1400), _numbers),
    if (_result.records.isNotEmpty)
      (const Duration(milliseconds: 650), _records),
    if (_week != null) (const Duration(milliseconds: 750), _programme),
    (const Duration(milliseconds: 750), _level),
    if (_result.awards.isNotEmpty)
      (
        const Duration(milliseconds: 1900),
        (_) => AwardPlates(awards: _result.awards),
      ),
    (const Duration(milliseconds: 1300), _question),
  ];

  @override
  Widget build(BuildContext context) {
    final w = _workout;
    return Night(
      child: w == null
          ? const _Nothing()
          : PopScope(
              // Going back does the same as the button.
              canPop: false,
              onPopInvokedWithResult: (gone, _) => gone ? null : _leave(),
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 16),
                child: Column(
                  children: [
                    Expanded(
                      child: Listener(
                        onPointerDown: (_) => _touched = true,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding:
                              KScreen.pagePadding(context) +
                              EdgeInsets.only(
                                top: MediaQuery.paddingOf(context).top + 12,
                                bottom: 24,
                              ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ExerciseFigure(
                                'celebrate',
                                key: _athlete,
                                height: (MediaQuery.sizeOf(context).height * .2)
                                    .clamp(110, 190),
                                label: 'The athlete jumps for joy',
                              ),
                              for (var i = 0; i < _shown; i++)
                                Landing(
                                  key: ValueKey(i),
                                  thud: i == 0 ? Haptic.heavy : Haptic.medium,
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                      top: i == 0 ? 18 : 26,
                                    ),
                                    child: _facts[i].$2(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: KScreen.pagePadding(context),
                      child: KButton('Done', expand: true, onPressed: _leave),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  // The facts -----------------------------------------------------------------

  Widget _headline(BuildContext context) {
    final k = context.k;
    final w = _workout!;
    final kilos = _result.log.volume;
    final reps = [
      for (final s in w.log)
        if (!exerciseById(s.exerciseId).timed) s.reps,
    ].fold(0, (a, b) => a + b);
    final (num value, String unit, String? words) = kilos > 0
        ? (kilos.round(), 'kilos lifted', heavyAs(kilos))
        : reps > 0
        ? (reps, 'reps', null)
        : (_result.log.minutes, 'minutes of work', null);
    return Column(
      children: [
        Text(
          '${w.name} done',
          textAlign: TextAlign.center,
          style: KType.title.tint(k.onFloorMuted),
        ),
        const V(8),
        MediaQuery.withNoTextScaling(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RollingNumber(
              value,
              format: Fmt.number,
              style: KType.hero.size(88).tint(k.onFloor),
              mass: Mass.kg25,
            ),
          ),
        ),
        const V(4),
        Text(unit, style: KType.title.tint(k.onFloor)),
        if (words != null) ...[
          const V(4),
          Text(
            words,
            textAlign: TextAlign.center,
            style: KType.body.size(16.5).tint(k.floorAccent),
          ),
        ],
      ],
    );
  }

  Widget _numbers(BuildContext context) => Text(
    '${Fmt.count(_result.log.sets.length, 'set')} in ${Fmt.minutes(_result.log.minutes)}',
    textAlign: TextAlign.center,
    style: KType.title.tint(context.k.onFloor),
  );

  Widget _records(BuildContext context) {
    final k = context.k;
    return Column(
      children: [
        for (final r in _result.records)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                const PlateMark(icon: Ph.trendUp, size: 42),
                const H(Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exerciseById(r.exerciseId).name,
                        style: KType.heading.tint(k.onFloor),
                      ),
                      if (_before[r.exerciseId] case final old?)
                        Text(
                          'Before: ${setText(old.set)}',
                          style: KType.caption.tint(k.onFloorMuted),
                        ),
                    ],
                  ),
                ),
                const H(Gap.sm),
                Text(setText(r), style: KType.heading.tint(k.floorAccent)),
              ],
            ),
          ),
      ],
    );
  }

  /// The last plate of the week goes on the bar of the training tab.
  Widget _programme(BuildContext context) {
    final k = context.k;
    final (:program, :done) = _week!;
    final week = done ~/ program.days.length;
    return Column(
      children: [
        ProgramBar(
          days: program.days.length,
          weeks: program.weeks,
          done: done,
          before: done - 1,
          height: 76,
          delay: const Duration(milliseconds: 260),
        ),
        const V(10),
        Text(
          week >= program.weeks
              ? 'That was all of ${program.name}'
              : 'Week $week of ${program.weeks} done',
          textAlign: TextAlign.center,
          style: KType.title.tint(k.onFloor),
        ),
      ],
    );
  }

  Widget _level(BuildContext context) =>
      LevelRing(before: _xp, gained: _result.xp);

  Widget _question(BuildContext context) {
    final k = context.k;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'How did it feel?',
          textAlign: TextAlign.center,
          style: KType.title.tint(k.onFloor),
        ),
        FeelPicker(value: _feel, onChanged: (v) => setState(() => _feel = v)),
        const V(Gap.md),
        SmoothSize(
          duration: Motion.base,
          child: _writing
              ? KField(
                  label: 'Note to yourself and your coach',
                  controller: _note,
                  hint: 'What to remember next time',
                  maxLines: 3,
                  maxLength: 240,
                  autofocus: true,
                  capitalization: TextCapitalization.sentences,
                )
              : Center(
                  child: KButton(
                    'Add a note',
                    icon: Ph.pencilSimple,
                    kind: KButtonKind.ghost,
                    size: KButtonSize.medium,
                    onPressed: _write,
                  ),
                ),
        ),
      ],
    );
  }
}

/// Opened without a finished workout, for example from an old link.
class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: SingleChildScrollView(
        child: EmptyState(
          title: 'Nothing to celebrate yet',
          body: 'Finish a workout and your result shows up here.',
          action: 'Go to training',
          onAction: () => context.go('/member/train'),
        ),
      ),
    ),
  );
}
