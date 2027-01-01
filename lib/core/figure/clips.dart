import 'clips_bodyweight.dart';
import 'clips_strength.dart';
import 'clips_studio.dart';
import 'rig.dart';

/// Every movement the athlete can perform, by id.
final Map<String, MotionClip> motionClips = {
  for (final c in [...strengthClips, ...bodyweightClips, ...studioClips])
    c.id: c,
};

/// The moment of its loop that tells most about a movement, 0 to 1: where the
/// muscles work hardest, unless another one reads better.
double tellingMoment(String motion) => _moments.putIfAbsent(motion, () {
  final clip = motionClips[motion] ?? motionClips['idle']!;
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
