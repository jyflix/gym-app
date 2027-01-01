import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/clips.dart';
import '../../../core/figure/exercise_figure.dart';

/// Moment of the loop that says most about a movement: where it is hardest.
double tellingMoment(String motion) {
  final clip = motionClips[motion] ?? motionClips['idle']!;
  var best = clip.keys.first;
  for (final key in clip.keys) {
    if (key.effort > best.effort) best = key;
  }
  return best.at / (clip.stride ? 2 : 1);
}

/// The athlete holding the most telling pose of a movement, as a small square
/// picture.
///
/// With [playing] they start to move from there. When it stops they finish the
/// repetition and hold the pose again.
class TellingPose extends StatefulWidget {
  const TellingPose(
    this.motion, {
    super.key,
    this.size = 56,
    this.playing = false,
    this.heroTag,
  });

  final String motion;
  final double size;
  final bool playing;

  /// Lets the athlete walk over to the next screen.
  final Object? heroTag;

  @override
  State<TellingPose> createState() => _TellingPoseState();
}

class _TellingPoseState extends State<TellingPose>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    value: tellingMoment(widget.motion),
    animationBehavior: AnimationBehavior.preserve,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TellingPose old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) {
      _c.value = tellingMoment(widget.motion);
    }
    _sync();
  }

  void _sync() {
    final clip = motionClips[widget.motion] ?? motionClips['idle']!;
    _c.duration = Duration(milliseconds: (clip.seconds * 1000).round());
    if (Motion.reduced(context)) {
      _c.value = tellingMoment(widget.motion);
    } else if (widget.playing) {
      if (!_c.isAnimating) _c.repeat();
    } else if (_c.isAnimating) {
      _settle();
    }
  }

  void _settle() {
    final to = tellingMoment(widget.motion);
    Duration share(double part) => _c.duration! * part;
    if (_c.value <= to) {
      _c.animateTo(to, duration: share(to - _c.value));
      return;
    }
    _c.animateTo(1, duration: share(1 - _c.value)).whenComplete(() {
      if (widget.playing) return;
      _c
        ..value = 0
        ..animateTo(to, duration: share(to));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    Widget figure = ExerciseFigure(
      widget.motion,
      height: size * .9,
      onFloor: false,
      phase: _c,
    );
    if (widget.heroTag case final tag?) figure = Hero(tag: tag, child: figure);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.fromLTRB(size * .06, size * .1, size * .06, 0),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: context.k.sunken,
          borderRadius: BorderRadius.circular(size * .24),
        ),
        child: figure,
      ),
    );
  }
}
