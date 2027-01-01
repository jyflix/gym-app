import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/clips.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../core/figure/rig.dart';
import '../../../data/data.dart';
import 'telling_pose.dart';

/// The athlete doing an exercise, as big as there is room for, with the coach's
/// cue for each part of the movement above.
class CoachedFigure extends StatefulWidget {
  const CoachedFigure(
    this.exercise, {
    super.key,
    this.playing = true,
    this.heroTag,
  });

  final Exercise exercise;
  final bool playing;

  /// Lets the athlete walk in from the page before.
  final Object? heroTag;

  @override
  State<CoachedFigure> createState() => _CoachedFigureState();
}

class _CoachedFigureState extends State<CoachedFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_listen);
  final _cue = ValueNotifier<String?>(null);

  MotionClip get _clip =>
      motionClips[widget.exercise.motion] ?? motionClips['idle']!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CoachedFigure old) {
    super.didUpdateWidget(old);
    if (old.exercise.id != widget.exercise.id) _c.value = 0;
    _sync();
  }

  void _sync() {
    _c.duration = Duration(milliseconds: (_clip.seconds * 1000).round());
    if (Motion.reduced(context)) {
      _c.value = tellingMoment(widget.exercise.motion);
    } else if (!widget.playing) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
    _listen();
  }

  void _listen() => _cue.value = _clip.at(_c.value).$3;

  @override
  void dispose() {
    _c.dispose();
    _cue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        // On small phones the athlete needs all the room there is.
        final cue = box.maxHeight > 150
            ? MediaQuery.textScalerOf(context).scale(26)
            : 0.0;
        // Low and wide movements don't need all the height. The cue follows.
        final stage = _clip.stage;
        final height = math.min(
          box.maxHeight - cue,
          box.maxWidth * stage.height.abs() / stage.width.abs(),
        );
        Widget figure = ExerciseFigure(
          widget.exercise.motion,
          height: height,
          phase: _c,
          showTrack: true,
          label: 'Animated demonstration of ${widget.exercise.name}',
        );
        if (widget.heroTag case final tag?) {
          figure = Hero(tag: tag, child: figure);
        }
        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (cue > 0)
              SizedBox(
                height: cue,
                child: ValueListenableBuilder(
                  valueListenable: _cue,
                  // One cue goes before the next one comes, or nobody can read
                  // either.
                  builder: (context, text, _) => AnimatedSwitcher(
                    duration: Motion.base,
                    switchInCurve: const Interval(.5, 1),
                    switchOutCurve: const Interval(.5, 1),
                    child: Text(
                      text ?? '',
                      key: ValueKey(text),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: KType.label.size(15).tint(k.onFloorMuted),
                    ),
                  ),
                ),
              ),
            figure,
          ],
        );
      },
    );
  }
}
