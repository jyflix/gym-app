import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../core/figure/clips.dart';
import '../../core/figure/exercise_figure.dart';
import '../../data/data.dart';
import 'class_words.dart';

/// How hard a class is: one to five little plates on the end of a bar.
class LoadMark extends StatelessWidget {
  const LoadMark(
    this.intensity, {
    super.key,
    this.height = 15,
    this.onFloor = false,
  });

  final int intensity;
  final double height;

  /// Colours for the dark floor.
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Semantics(
      label: 'Intensity $intensity of 5, ${intensityWord(intensity)}',
      child: CustomPaint(
        size: Size(height * 2.25, height),
        painter: _LoadPainter(
          count: intensity.clamp(1, 5),
          plate: onFloor ? k.onFloor : k.ink,
          bar: onFloor
              ? k.onFloorMuted.withValues(alpha: .5)
              : k.faint.withValues(alpha: .55),
        ),
      ),
    );
  }
}

class _LoadPainter extends CustomPainter {
  const _LoadPainter({
    required this.count,
    required this.plate,
    required this.bar,
  });

  final int count;
  final Color plate;
  final Color bar;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final mid = h / 2;
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        mid - h * .09,
        size.width,
        mid + h * .09,
        Radius.circular(h * .09),
      ),
      Paint()..color = bar,
    );
    final wide = h * .27;
    final step = (size.width - h * .2) / 5;
    final paint = Paint()..color = plate;
    for (var i = 0; i < count; i++) {
      final x = h * .1 + step * i + (step - wide) / 2;
      canvas.drawRRect(
        RRect.fromLTRBR(x, 0, x + wide, h, Radius.circular(wide * .42)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LoadPainter old) =>
      old.count != count || old.plate != plate || old.bar != bar;
}

/// Fills up as spots are taken.
class SpotsBar extends StatelessWidget {
  const SpotsBar({super.key, required this.session});

  final ClassSession session;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      from: 0,
      to: session.fill.clamp(0, 1),
      mass: Mass.kg25,
      delay: const Duration(milliseconds: 200),
      builder: (context, v, _) => CustomPaint(
        size: const Size(double.infinity, 5),
        painter: _BarPainter(
          value: v.clamp(0, 1),
          fill: k.accentInk,
          track: k.ink.withValues(alpha: .13),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  const _BarPainter({
    required this.value,
    required this.fill,
    required this.track,
  });

  final double value;
  final Color fill;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, r),
      Paint()..color = track,
    );
    if (value <= 0) return;
    final w = math.max(size.height, size.width * value);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & Size(w, size.height), r),
      Paint()..color = fill,
    );
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value || old.fill != fill || old.track != track;
}

/// The athlete holding the hardest moment of a movement, as a small picture.
class StillAthlete extends StatelessWidget {
  const StillAthlete(this.motion, {super.key, required this.height});

  final String motion;
  final double height;

  static final _peaks = <String, Animation<double>>{};

  /// Where in its loop a movement asks the most of you: its most telling
  /// picture.
  static Animation<double> _peakOf(String motion) =>
      _peaks.putIfAbsent(motion, () {
        final clip = motionClips[motion];
        if (clip == null) return kAlwaysDismissedAnimation;
        final key = clip.keys.reduce((a, b) => b.effort > a.effort ? b : a);
        return AlwaysStoppedAnimation(key.at / (clip.stride ? 2 : 1));
      });

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ExerciseFigure(
      motion,
      height: height,
      onFloor: false,
      playing: false,
      phase: _peakOf(motion),
    ),
  );
}

/// Carries the athlete from a ticket to the stage and back: the picture on the
/// ticket fades into the one that moves.
class AthleteHero extends StatelessWidget {
  const AthleteHero({super.key, required this.tag, required this.child});

  final String tag;
  final Widget child;

  @override
  Widget build(BuildContext context) => Hero(
    tag: tag,
    flightShuttleBuilder: (context, animation, direction, from, to) {
      final push = direction == HeroFlightDirection.push;
      final small = ((push ? from : to).widget as Hero).child;
      final big = ((push ? to : from).widget as Hero).child;
      return Stack(
        fit: StackFit.expand,
        children: [
          FadeTransition(opacity: ReverseAnimation(animation), child: small),
          FadeTransition(opacity: animation, child: big),
        ],
      );
    },
    child: child,
  );
}
