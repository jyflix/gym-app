import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import 'giant_time.dart';
import 'interval_plan.dart';

/// Everything a room sees during one stretch: the ground in the colour of what
/// to do, the time as big as it gets, and an athlete who shows how.
class IntervalPage extends StatelessWidget {
  const IntervalPage({
    super.key,
    required this.moment,
    required this.motion,
    required this.frames,
    required this.share,
    required this.runs,
    required this.top,
    required this.plan,
    this.athlete,
  });

  final IntervalMoment moment;

  /// What the athlete does while the room works.
  final String motion;

  /// Repaints the plate.
  final Listenable frames;

  /// Share of the stretch that is left.
  final ValueGetter<double> share;

  /// Nothing moves while it is paused.
  final bool runs;

  /// Room for the bar with the rounds.
  final double top;
  final IntervalPlan plan;

  /// Finds the athlete, for the applause.
  final Key? athlete;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final phase = moment.phase;
    final works = phase == IntervalPhase.work;
    final over = phase == IntervalPhase.done;
    final ground = works ? k.accent : k.floor;
    final ink = works ? k.onAccent : k.onFloor;
    final (clip, play) = switch (phase) {
      IntervalPhase.ready => ('idle', true),
      IntervalPhase.work => (motion, true),
      IntervalPhase.rest => ('sit_rest', true),
      IntervalPhase.done => ('celebrate', true),
    };
    return RubberFloor(
      color: ground,
      flecks: works ? Color.lerp(k.accent, Colors.white, .5) : null,
      density: works ? .55 : .8,
      seed: 7,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final height = box.maxHeight - top - _foot;
            final disc = math
                .min(box.maxWidth - 24, height * .56)
                .floorToDouble();
            final figure = height * .28;
            return Padding(
              padding: EdgeInsets.only(top: top),
              child: Column(
                children: [
                  SizedBox(
                    height: height * .135,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: FittedBox(
                        child: FlexText(
                          over ? 'That\'s it' : phase.label,
                          style: KType.hero.size(54).tint(ink),
                          mass: Mass.kg5,
                        ),
                      ),
                    ),
                  ),
                  SizedBox.square(
                    dimension: disc,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: CustomPaint(
                              painter: DrainPainter(
                                repaint: frames,
                                share: over ? () => 1 : share,
                                plate: works
                                    ? Color.lerp(k.accent, Colors.black, .36)!
                                    : phase == IntervalPhase.ready
                                    ? k.floorRaised
                                    : k.accent,
                                track: works
                                    ? Color.lerp(k.accent, Colors.black, .1)!
                                    : Color.lerp(k.floor, Colors.black, .28)!,
                              ),
                            ),
                          ),
                        ),
                        if (over)
                          _Result(plan: plan, size: disc)
                        else
                          SizedBox(
                            width: disc * .9,
                            height: disc * .68,
                            child: GiantTime(
                              seconds: moment.seconds,
                              color: ink,
                              counts: runs,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  // White on white: the athlete must not vanish on a ground in
                  // their own colour.
                  Theme(
                    data: _neutral(works ? Plate.white : k.plate),
                    child: ExerciseFigure(
                      clip,
                      key: athlete,
                      height: figure,
                      playing: play && runs,
                      label: works ? 'The athlete shows the movement' : null,
                    ),
                  ),
                  const V(_foot),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Room for the controls below the athlete.
  static const _foot = 82.0;

  static final Map<Plate, ThemeData> _themes = {};

  static ThemeData _neutral(Plate plate) =>
      _themes[plate] ??= buildKTheme(plate, Brightness.dark);
}

/// What the room has done, on a full plate.
class _Result extends StatelessWidget {
  const _Result({required this.plan, required this.size});

  final IntervalPlan plan;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = context.k.onAccent;
    return MediaQuery.withNoTextScaling(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            Fmt.clockTime(Duration(seconds: plan.total)),
            style: KType.hero.size(size * .25).tint(ink),
          ),
          Text(
            Fmt.count(plan.rounds, 'round'),
            style: KType.title.size(size * .085).tint(ink),
          ),
        ],
      ),
    );
  }
}
