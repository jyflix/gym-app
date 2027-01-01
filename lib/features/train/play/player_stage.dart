import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../core/figure/exercise_figure.dart';
import '../../../domain/domain.dart';
import '../active_workout.dart';
import 'exercise_pages.dart';
import 'night.dart';

/// The athlete doing the exercise. Steps aside for the plate.
class PlayerStage extends StatelessWidget {
  const PlayerStage({
    super.key,
    required this.morph,
    required this.workout,
    required this.resting,
    required this.onTurn,
    required this.onOpen,
  });

  final Animation<double> morph;
  final ActiveWorkout? workout;
  final bool resting;
  final ValueChanged<int> onTurn;

  /// The athlete was tapped, to see how it is done.
  final ValueChanged<Exercise> onOpen;

  @override
  Widget build(BuildContext context) {
    final w = workout;
    if (w == null) return const SizedBox.shrink();
    return IgnorePointer(
      ignoring: resting,
      child: AnimatedBuilder(
        animation: morph,
        builder: (context, child) {
          final v = morph.value;
          return Opacity(
            opacity: (1 - v * 2).clamp(0, 1),
            child: Transform.scale(
              scale: 1 - .12 * v.clamp(0, 1),
              alignment: Alignment.bottomCenter,
              child: child,
            ),
          );
        },
        child: AnimatedSwitcher(
          duration: Motion.base,
          child: w.isComplete || w.items.isEmpty
              ? _Alone(w.isComplete ? 'celebrate' : 'idle')
              : ExercisePages(
                  exercises: [for (final i in w.items) i.exercise],
                  at: w.at,
                  hidden: resting,
                  onTurn: onTurn,
                  onOpen: onOpen,
                ),
        ),
      ),
    );
  }
}

/// The athlete when there is no exercise to show.
class _Alone extends StatelessWidget {
  const _Alone(this.motion);

  final String motion;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Align(
      alignment: Alignment.bottomCenter,
      child: ExerciseFigure(motion, height: math.min(360, box.maxHeight)),
    ),
  );
}

/// The athlete on a bench in front of the plate. After a new best they jump for
/// joy first, and they get up when it is time.
class PlateAthlete extends StatelessWidget {
  const PlateAthlete({super.key, required this.morph, required this.motion});

  final Animation<double> morph;
  final String motion;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: morph,
      builder: (context, child) {
        final v = morph.value;
        if (v < .6) return const SizedBox.shrink();
        return Opacity(
          opacity: ((v - .6) * 3).clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, 40 * math.max(0, 1 - v)),
            child: child,
          ),
        );
      },
      // In grey, because green things would vanish in front of a green plate.
      child: Night.neutral(
        child: LayoutBuilder(
          builder: (context, box) => AnimatedSwitcher(
            duration: Motion.base,
            child: ExerciseFigure(
              motion,
              key: ValueKey(motion),
              height: box.maxHeight,
              label: motion == 'celebrate' ? 'A new best' : 'Resting',
            ),
          ),
        ),
      ),
    ),
  );
}
