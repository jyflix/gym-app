import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/clips.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../data/data.dart';
import '../exercise/still_figure.dart';
import 'day_plates.dart';
import 'program_facts.dart';
import 'spotlight.dart';

/// A programme with a trailer: while the card is in the [Spotlight], the athlete
/// shows a rep of the main lifts, and the plate of their day lights up.
class ProgramCard extends StatefulWidget {
  const ProgramCard({super.key, required this.program, this.tag});

  final Program program;

  /// Why it suits the person.
  final String? tag;

  @override
  State<ProgramCard> createState() => _ProgramCardState();
}

class _ProgramCardState extends State<ProgramCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && _plays) _next();
    });
  SpotlightState? _spotlight;
  bool _plays = false;
  int _at = 0;

  late List<_Scene> _scenes = _Scene.of(widget.program);
  _Scene get _scene => _scenes[_at % _scenes.length];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spotlight != null) return;
    _spotlight = Spotlight.maybeOf(context)
      ?..enter(widget.program.id, context)
      ..on.addListener(_look);
  }

  @override
  void didUpdateWidget(ProgramCard old) {
    super.didUpdateWidget(old);
    if (identical(old.program, widget.program)) return;
    _scenes = _Scene.of(widget.program);
  }

  void _look() {
    final plays =
        _spotlight?.on.value == widget.program.id && !Motion.reduced(context);
    if (plays == _plays) return;
    _plays = plays;
    plays ? _play() : _rest();
  }

  void _play() {
    if (_clock.value == 1) return _next();
    _clock
      ..duration = _scene.length
      ..forward();
  }

  void _next() {
    _clock.value = 0;
    setState(() => _at++);
    _play();
  }

  /// Ends the rep in the pose it began with.
  void _rest() {
    final reps = _scene.reps;
    _clock.animateTo(
      (_clock.value * reps).round() / reps,
      duration: Motion.slow,
      curve: Motion.enter,
    );
  }

  @override
  void dispose() {
    _spotlight
      ?..on.removeListener(_look)
      ..leave(widget.program.id);
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final p = widget.program;
    final scene = _scene;
    return KCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push('/member/program/${p.id}'),
      label: [
        p.name,
        ?widget.tag,
        p.purpose,
        p.commitment,
        for (final d in p.days) d.name,
      ].join('. '),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 0),
            child: Row(
              children: [
                if (widget.tag case final tag?) ...[
                  StatusTag(tag, tone: Tone.accent),
                  const H(Gap.md),
                ],
                Expanded(child: _Caption(scene.exercise.name)),
              ],
            ),
          ),
          const V(2),
          // The next athlete walks in from the right, so keep them inside.
          ClipRect(
            child: AnimatedSwitcher(
              duration: Motion.slow,
              switchInCurve: Motion.enter,
              switchOutCurve: Motion.exit,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(.12, 0),
                    end: Offset.zero,
                  ).animate(a),
                  child: child,
                ),
              ),
              child: ExerciseFigure(
                scene.exercise.motion,
                key: ValueKey(_at),
                height: 154,
                onFloor: false,
                phase: _clock.drive(scene),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.name, style: KType.title.tint(k.ink)),
                const V(3),
                Text(
                  '${p.purpose}, ${Fmt.count(p.weeks, 'week')}',
                  style: KType.caption.size(14).tint(k.muted),
                ),
                const V(Gap.lg),
                DayPlates(
                  days: p.days,
                  lit: (day) => day == scene.day || Motion.reduced(context),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Names the exercise of the trailer, on the right.
class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.base,
    reverseDuration: const Duration(milliseconds: 80),
    layoutBuilder: (child, old) =>
        Stack(alignment: Alignment.centerRight, children: [...old, ?child]),
    child: Align(
      key: ValueKey(text),
      alignment: Alignment.centerRight,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: KType.caption.tint(context.k.muted),
      ),
    ),
  );
}

/// One exercise of the trailer. Turns the time of the scene, 0 to 1, into the
/// moment of the movement: whole reps, from the most telling pose and back.
class _Scene extends Animatable<double> {
  _Scene(this.day, this.exercise)
    : _from = tellingMoment(exercise.motion),
      reps = math.max(1, (2.4 / clipOf(exercise).seconds).round());

  /// The first lifts of every day, or only the first one when there are many.
  static List<_Scene> of(Program p) => [
    for (final (i, day) in p.days.indexed)
      for (final item in day.items.take(p.days.length > 4 ? 1 : 2))
        _Scene(i, exerciseById(item.exerciseId)),
  ];

  final int day;
  final Exercise exercise;
  final double _from;
  final int reps;

  Duration get length =>
      Duration(milliseconds: (clipOf(exercise).seconds * reps * 1000).round());

  @override
  double transform(double t) => (_from + t * reps) % 1;
}

/// The programme the member follows now.
class CurrentProgramCard extends ConsumerWidget {
  const CurrentProgramCard({super.key, required this.memberId});

  final String memberId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final next = ref.watch(gymProvider.select((g) => g.nextWorkout(memberId)));
    if (next == null) return const SizedBox.shrink();
    final (:program, :index, :week, :day) = next;
    return FloorCard(
      onTap: () => context.push('/member/program/${program.id}'),
      label:
          'You follow ${program.name}. Week $week of ${program.weeks}. '
          '${day.name} is next',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(program.name, style: KType.title.tint(k.onFloor)),
              ),
              const H(Gap.md),
              Text(
                'Week $week of ${program.weeks}',
                style: KType.label.tint(k.floorAccent),
              ),
            ],
          ),
          const V(3),
          Text(
            'You follow this. ${day.name} is next.',
            style: KType.caption.size(14).tint(k.onFloorMuted),
          ),
          const V(Gap.lg),
          DayPlates(
            days: program.days,
            lit: (i) => i < index,
            next: index,
            onFloor: true,
          ),
        ],
      ),
    );
  }
}
