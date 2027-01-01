import 'clips_bodyweight.dart';
import 'clips_strength.dart';
import 'clips_studio.dart';
import 'rig.dart';

/// Every movement the athlete can perform, by id.
final Map<String, MotionClip> motionClips = {
  for (final c in [...strengthClips, ...bodyweightClips, ...studioClips])
    c.id: c,
};
