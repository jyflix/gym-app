import '../../../data/data.dart';
import 'still_figure.dart';

/// Links the written steps of an exercise to its movement: for each step the
/// moment of the loop that shows it, 0 to 1.
///
/// While the athlete moves, the step that is being done is the one with the
/// nearest moment.
class StepMoments {
  const StepMoments._(this._at);

  /// Null when the steps are tips for the whole time, such as for a run.
  static StepMoments? of(Exercise exercise) {
    final at = stepMoments[exercise.id];
    if (at == null || at.length != exercise.steps.length) return null;
    return StepMoments._(at);
  }

  final List<double?> _at;

  int stepAt(double phase) {
    var best = 0;
    var near = 1.0;
    for (final (i, moment) in _at.indexed) {
      if (moment == null) continue;
      final away = loopDistance(phase, moment).abs();
      if (away >= near) continue;
      near = away;
      best = i;
    }
    return best;
  }

  /// A step that only prepares the movement shows the one after it.
  double momentOf(int step) =>
      _at[step] ??
      _at.skip(step).nonNulls.firstOrNull ??
      _at.nonNulls.firstOrNull ??
      0;
}

/// The moments by exercise, in the order of its steps. Null is for steps before
/// or after the movement. For a stride they count within one step.
const stepMoments = <String, List<double?>>{
  'back_squat': [.93, .03, .42, .68],
  'deadlift': [.93, .99, .18, .58],
  'romanian_deadlift': [.95, .2, .42, .68],
  'bench_press': [.93, .02, .42, .72],
  'incline_press': [null, .48, .75, .2],
  'overhead_press': [.93, .03, .22, .47],
  'barbell_row': [.93, .03, .38, .7],
  'hip_thrust': [.93, .03, .3, .58],
  'dumbbell_curl': [.97, .25, .46, .7],
  'lateral_raise': [.98, .33, .7],
  'goblet_squat': [.95, .42, .7],
  'split_squat': [.95, .42, .7, null],
  'shoulder_press': [.97, .3, .7],
  'dumbbell_row': [.93, .25, .6],
  'kettlebell_swing': [0, .2, .5, .82],
  'calf_raise': [null, .88, .35],
  'push_up': [.98, .42, .7],
  'pull_up': [.97, .25, .5, .75],
  'dip': [.97, .42, .72],
  'sit_up': [.98, .3, .7],
  'leg_raise': [.97, .33, .62],
  'burpee': [.12, .35, .72],
  'jumping_jack': [.33, .72, .98],
  'box_jump': [.98, .17, .42, .74],
  'glute_bridge': [.97, .28, .58],
  'walking_lunge': [.96, .4, null],
  'rower': [.14, .36, .65],
  'lat_pulldown': [.97, .35, .7],
  'triceps_pushdown': [.97, .35, .72],
  'leg_press': [.97, .45, .72],
  'cable_row': [.97, .38, .78],
  'leg_extension': [.97, .36, .7],
  'jab_cross': [.92, .25, .5],
  'sun_flow': [.02, .3, .52],
  'warrior': [.9, .02, .22],
  'cat_cow': [null, .98, .45],
  'forward_fold': [.2, .38, .58],
};
