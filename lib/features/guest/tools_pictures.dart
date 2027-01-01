import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/exercise_figure.dart';

/// The athlete as busy as someone who trains [days] times a week: sitting,
/// walking or running.
class BusyAthlete extends StatelessWidget {
  const BusyAthlete({super.key, required this.days, required this.height});

  final int days;
  final double height;

  @override
  Widget build(BuildContext context) {
    final motion = switch (days) {
      0 => 'sit_rest',
      < 3 => 'walk',
      _ => 'run',
    };
    return AnimatedSwitcher(
      duration: Motion.base,
      child: ExerciseFigure(
        motion,
        key: ValueKey(motion),
        height: height,
        speed: switch (days) {
          1 => .8,
          3 => .8,
          > 4 => 1.15,
          _ => 1,
        },
        glow: false,
      ),
    );
  }
}

/// A heart that beats at [bpm], so you can see how fast that is.
class BeatingHeart extends StatefulWidget {
  const BeatingHeart({super.key, required this.bpm, required this.size});

  final int bpm;
  final double size;

  @override
  State<BeatingHeart> createState() => _BeatingHeartState();
}

class _BeatingHeartState extends State<BeatingHeart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _beat = AnimationController(
    vsync: this,
    duration: _pace,
  );

  Duration get _pace => Duration(milliseconds: 60000 ~/ widget.bpm);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    Motion.reduced(context) ? _beat.stop() : _beat.repeat();
  }

  @override
  void didUpdateWidget(BeatingHeart old) {
    super.didUpdateWidget(old);
    if (old.bpm == widget.bpm) return;
    _beat.duration = _pace;
    // Goes on from where it is in the beat, only faster or slower.
    if (_beat.isAnimating) _beat.repeat();
  }

  @override
  void dispose() {
    _beat.dispose();
    super.dispose();
  }

  /// A strong beat and a soft one right after it.
  static double _squeeze(double t) {
    double bump(double at, double width) {
      final d = (t - at) / width;
      return math.exp(-d * d);
    }

    return bump(.12, .07) + .5 * bump(.34, .08);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: 'A heart beating ${widget.bpm} times a minute',
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _beat,
          builder: (context, heart) {
            final t = _beat.value;
            return Stack(
              alignment: Alignment.center,
              children: [
                // Every beat sends out a ring.
                Opacity(
                  opacity: _beat.isAnimating ? .4 * (1 - t) * (1 - t) : 0,
                  child: Transform.scale(
                    scale: .7 + .75 * Curves.easeOut.transform(t),
                    child: Container(
                      width: widget.size,
                      height: widget.size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: k.onFloor, width: 2),
                      ),
                    ),
                  ),
                ),
                Transform.scale(scale: .84 + .16 * _squeeze(t), child: heart),
              ],
            );
          },
          child: Icon(Ph.heartFill, size: widget.size * .8, color: k.onFloor),
        ),
      ),
    );
  }
}
