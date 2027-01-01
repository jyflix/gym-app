import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../core/figure/clips.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../core/figure/rig.dart';
import '../../../data/data.dart';

/// The clip of an exercise, or the idle stance when there is none.
MotionClip clipOf(Exercise exercise) =>
    motionClips[exercise.motion] ?? motionClips['idle']!;

/// The moment that tells most about a movement, 0 to 1 through its loop: where
/// the target muscles work hardest, unless another one reads better.
double tellingMoment(Exercise exercise) =>
    _moments.putIfAbsent(exercise.motion, () {
      final clip = clipOf(exercise);
      final hardest = clip.keys.reduce((a, b) => b.effort > a.effort ? b : a);
      return hardest.at / (clip.stride ? 2 : 1);
    });

final _moments = <String, double>{
  'deadlift': .05,
  'kettlebell_swing': .5,
  'dumbbell_curl': .25,
  'burpee': .74,
  'box_jump': .3,
  'jab_cross': .5,
  'triceps_pushdown': .3,
};

/// The shortest way from one moment of a loop to another, between -.5 and .5.
double loopDistance(double from, double to) {
  final d = (to - from) % 1;
  return d > .5 ? d - 1 : d;
}

/// Lets the [StillFigure]s below it perform, one at a time: the one a finger is
/// on. There is one clock for all of them, so a long list never moves more than
/// a single athlete.
class RepStage extends StatefulWidget {
  const RepStage({super.key, required this.child});

  final Widget child;

  static RepStageState? _of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_StageScope>()?.stage;

  @override
  State<RepStage> createState() => RepStageState();
}

class RepStageState extends State<RepStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  late final Animation<double> _phase = _clock.drive(const Loop());

  /// Id of the exercise that is moving.
  final ValueNotifier<String?> _moving = ValueNotifier(null);

  void _start(Exercise e) {
    if (Motion.reduced(context)) return;
    _clock.value = _moving.value == e.id ? _phase.value : tellingMoment(e);
    _moving.value = e.id;
    _clock.repeat(
      min: 0,
      max: 1,
      period: Duration(milliseconds: (clipOf(e).seconds * 1000).round()),
    );
  }

  /// Comes to rest in the pose it started from.
  void _rest(Exercise e) {
    if (!mounted || _moving.value != e.id) return;
    final at = _phase.value;
    _clock
      ..value = at
      ..animateTo(
        at + loopDistance(at, tellingMoment(e)),
        duration: Motion.slow,
        curve: Motion.enter,
      ).whenComplete(() {
        if (mounted) _moving.value = null;
      });
  }

  @override
  void dispose() {
    _clock.dispose();
    _moving.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _StageScope(stage: this, child: widget.child);
}

class _StageScope extends InheritedWidget {
  const _StageScope({required this.stage, required super.child});

  final RepStageState stage;

  @override
  bool updateShouldNotify(_StageScope old) => old.stage != stage;
}

/// Keeps a clock that counts on and on between 0 and 1.
class Loop extends Animatable<double> {
  const Loop();

  @override
  double transform(double t) => t - t.floorToDouble();
}

/// Makes the [StillFigure] of [exercise] inside [child] perform for as long as a
/// finger is down.
class PerformOnTouch extends StatelessWidget {
  const PerformOnTouch({
    super.key,
    required this.exercise,
    required this.child,
  });

  final Exercise exercise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final stage = RepStage._of(context);
    return Listener(
      onPointerDown: (_) => stage?._start(exercise),
      onPointerUp: (_) => stage?._rest(exercise),
      onPointerCancel: (_) => stage?._rest(exercise),
      child: child,
    );
  }
}

/// The athlete in the most telling pose of an exercise. Put a list of them under
/// a [RepStage] and wrap each row or card in [PerformOnTouch].
class StillFigure extends StatefulWidget {
  const StillFigure(
    this.exercise, {
    super.key,
    this.height = 112,
    this.onFloor = false,
    this.showFloor = true,
    this.hero = false,
  });

  final Exercise exercise;
  final double height;
  final bool onFloor;
  final bool showFloor;

  /// Carries over to the exercise's own screen. Only where every exercise is
  /// shown once.
  final bool hero;

  @override
  State<StillFigure> createState() => _StillFigureState();
}

class _StillFigureState extends State<StillFigure> {
  RepStageState? _stage;
  late Animation<double> _still = AlwaysStoppedAnimation(
    tellingMoment(widget.exercise),
  );
  bool _moves = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stage = RepStage._of(context);
    if (stage == _stage) return;
    _stage?._moving.removeListener(_look);
    _stage = stage?.._moving.addListener(_look);
  }

  @override
  void didUpdateWidget(StillFigure old) {
    super.didUpdateWidget(old);
    if (old.exercise.id == widget.exercise.id) return;
    _still = AlwaysStoppedAnimation(tellingMoment(widget.exercise));
    _moves = _stage?._moving.value == widget.exercise.id;
  }

  void _look() {
    final moves = _stage?._moving.value == widget.exercise.id;
    if (moves != _moves) setState(() => _moves = moves);
  }

  @override
  void dispose() {
    _stage?._moving.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = _moves ? _stage!._phase : _still;
    final figure = ExcludeSemantics(
      child: ExerciseFigure(
        widget.exercise.motion,
        height: widget.height,
        onFloor: widget.onFloor,
        showFloor: widget.showFloor,
        phase: phase,
      ),
    );
    return widget.hero
        ? FigureHero(widget.exercise, phase: phase, child: figure)
        : figure;
  }
}

/// Carries the athlete from a card to the floor of the exercise's screen, and
/// back. On the way the pose blends into the one waiting at the other end.
class FigureHero extends StatelessWidget {
  const FigureHero(
    this.exercise, {
    super.key,
    required this.phase,
    required this.child,
  });

  final Exercise exercise;

  /// Where the athlete is in the movement.
  final Animation<double> phase;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: 'figure-${exercise.id}',
    flightShuttleBuilder: _fly,
    child: child,
  );

  Widget _fly(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final start = from.findAncestorWidgetOfExactType<FigureHero>()?.phase;
    final home = tellingMoment(exercise);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) => AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            // 1 on the dark floor, 0 on the card.
            final floor = animation.value.clamp(0.0, 1.0);
            final left = direction == HeroFlightDirection.push
                ? 1 - floor
                : floor;
            final now = start?.value ?? home;
            final pose = AlwaysStoppedAnimation(
              home + loopDistance(home, now) * left,
            );
            Widget athlete({required bool onFloor}) => ExerciseFigure(
              exercise.motion,
              height: box.maxHeight,
              onFloor: onFloor,
              showFloor: false,
              phase: pose,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                athlete(onFloor: false),
                Opacity(opacity: floor, child: athlete(onFloor: true)),
              ],
            );
          },
        ),
      ),
    );
  }
}
