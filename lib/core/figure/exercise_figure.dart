import 'package:material_ui/material_ui.dart';

import '../motion/springs.dart';
import '../theme/palette.dart';
import 'clips.dart';
import 'figure_painter.dart';
import 'rig.dart';

/// A looping, coached demonstration of one movement.
///
/// The working muscles glow while they do the work and the bar leaves its path
/// behind. Drag sideways over it to scrub when [scrubbable].
class ExerciseFigure extends StatefulWidget {
  const ExerciseFigure(
    this.motion, {
    super.key,
    this.height = 220,
    this.playing = true,
    this.speed = 1,
    this.onFloor = true,
    this.showTrack = false,
    this.showCue = false,
    this.showFloor = true,
    this.glow = true,
    this.scrubbable = false,
    this.phase,
    this.label,
  });

  /// Id of a clip in [motionClips]. Unknown ids show the idle stance.
  final String motion;
  final double height;

  /// A figure that never played rests on the hardest moment of its movement. One
  /// that is paused stays where it is.
  final bool playing;
  final double speed;

  /// Colours for the dark floor, or for a card.
  final bool onFloor;

  /// Traces the path of the bar.
  final bool showTrack;

  /// Shows the coaching cue of the current part of the movement.
  final bool showCue;
  final bool showFloor;
  final bool glow;
  final bool scrubbable;

  /// Drives the figure from outside instead of its own clock, for example to
  /// match a tempo timer.
  final Animation<double>? phase;
  final String? label;

  @override
  State<ExerciseFigure> createState() => _ExerciseFigureState();
}

class _ExerciseFigureState extends State<ExerciseFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);
  bool _held = false;

  MotionClip get _clip => motionClips[widget.motion] ?? motionClips['idle']!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ExerciseFigure old) {
    super.didUpdateWidget(old);
    if (old.motion != widget.motion) _c.value = 0;
    _sync();
  }

  void _sync() {
    _c.duration = Duration(
      milliseconds: (_clip.seconds * 1000 / widget.speed).round(),
    );
    final still = Motion.reduced(context);
    if ((still || !widget.playing) && !_held && _c.value == 0) {
      // Rest on the hardest moment: the most telling picture of the movement.
      final keys = _clip.keys;
      final hardest = keys.reduce((a, b) => b.effort > a.effort ? b : a);
      _c.value = hardest.at / (_clip.stride ? 2 : 1);
    }
    if (widget.playing && !_held && !still && widget.phase == null) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final clip = _clip;
    final phase = widget.phase ?? _c;
    Widget figure = RepaintBoundary(
      child: CustomPaint(
        size: Size(double.infinity, widget.height),
        painter: FigurePainter(
          clip: clip,
          phase: phase,
          style: widget.onFloor
              ? FigureStyle.onFloor(k)
              : FigureStyle.onSurface(k),
          showTrack: widget.showTrack,
          showFloor: widget.showFloor,
          glow: widget.glow,
        ),
      ),
    );
    if (widget.scrubbable) {
      figure = LayoutBuilder(
        builder: (context, box) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (_) {
            _held = true;
            _sync();
          },
          onHorizontalDragUpdate: (d) =>
              _c.value = (_c.value + d.delta.dx / box.maxWidth) % 1,
          onHorizontalDragEnd: (_) {
            _held = false;
            _sync();
          },
          onHorizontalDragCancel: () {
            _held = false;
            _sync();
          },
          child: figure,
        ),
      );
    }
    if (widget.showCue) {
      figure = Stack(
        alignment: Alignment.topCenter,
        children: [
          figure,
          Positioned(top: 0, child: _Cue(clip, phase, widget.onFloor)),
        ],
      );
    }
    return Semantics(
      image: true,
      label: widget.label ?? 'Animated demonstration',
      child: SizedBox(height: widget.height, child: figure),
    );
  }
}

class _Cue extends StatelessWidget {
  const _Cue(this.clip, this.phase, this.onFloor);

  final MotionClip clip;
  final Animation<double> phase;
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return AnimatedBuilder(
      animation: phase,
      builder: (context, _) {
        final cue = clip.at(phase.value).$3;
        return AnimatedSwitcher(
          duration: Motion.fast,
          child: cue == null
              ? const SizedBox.shrink()
              : Text(
                  cue,
                  key: ValueKey(cue),
                  style: Theme.of(context).textTheme.labelLarge!
                      .copyWith(color: onFloor ? k.onFloorMuted : k.muted),
                ),
        );
      },
    );
  }
}
