import 'package:flutter/animation.dart';

import '../../domain/muscle.dart';
import 'props.dart';
import 'rig.dart';

/// Barbell, dumbbell and kettlebell lifts.
final List<MotionClip> strengthClips = [
  MotionClip(
    id: 'idle',
    seconds: 3.6,
    stage: const Rect.fromLTRB(-34, -5, 34, 100),
    keys: [
      const Key(
        0,
        Pose(
          hip: Offset(-1, Bones.stand),
          lean: 1,
          hand: Bend(6, 12),
          handFar: Bend(14, 14),
          foot: Reach(-1.5, Bones.ankle),
          footFar: Reach(3, Bones.ankle),
        ),
      ),
      const Key(
        .5,
        Pose(
          hip: Offset(-1, Bones.stand - .4),
          lean: 2,
          nod: 1.5,
          shrug: .8,
          hand: Bend(8, 15),
          handFar: Bend(16, 17),
          foot: Reach(-1.5, Bones.ankle),
          footFar: Reach(3, Bones.ankle),
        ),
      ),
    ],
  ),
  _squat,
  _deadlift,
  _bench,
  _curl,
  _press,
];

Offset _onBack(Skeleton b) => b.shoulder - b.ahead * 4.4 - b.up * .6;
Offset _inHand(Skeleton b) => b.hand;

final _squat = MotionClip(
  id: 'back_squat',
  seconds: 3.4,
  stage: const Rect.fromLTRB(-40, -5, 40, 104),
  muscles: {Muscle.quads, Muscle.glutes},
  behind: [Props.barbellBehind(_onBack)],
  front: [Props.barEnd(_onBack)],
  track: _onBack,
  keys: const [
    Key(
      0,
      Pose(
        hip: Offset(-1.5, Bones.stand - .6),
        lean: 7,
        hand: Reach(-1.5, 78.5, flip: true),
        foot: Reach(-1, Bones.ankle),
        footFar: Reach(2.5, Bones.ankle),
      ),
      effort: .25,
      cue: 'Brace and sit down',
      ease: Curves.easeInOutSine,
    ),
    Key(
      .5,
      Pose(
        hip: Offset(-16, 25.5),
        lean: 37,
        nod: -14,
        hand: Reach(-1.5, 48, flip: true),
        foot: Reach(-1, Bones.ankle),
        footFar: Reach(2.5, Bones.ankle),
      ),
      effort: .75,
      cue: 'Hold',
      ease: Curves.linear,
    ),
    Key(
      .58,
      Pose(
        hip: Offset(-16, 25),
        lean: 37,
        nod: -14,
        hand: Reach(-1.5, 47.5, flip: true),
        foot: Reach(-1, Bones.ankle),
        footFar: Reach(2.5, Bones.ankle),
      ),
      effort: 1,
      cue: 'Drive up',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .92,
      Pose(
        hip: Offset(-1.5, Bones.stand - .4),
        lean: 6,
        hand: Reach(-1.5, 78.8, flip: true),
        foot: Reach(-1, Bones.ankle),
        footFar: Reach(2.5, Bones.ankle),
      ),
      effort: .3,
    ),
  ],
);

final _deadlift = MotionClip(
  id: 'deadlift',
  seconds: 3.4,
  stage: const Rect.fromLTRB(-42, -5, 40, 100),
  muscles: {Muscle.hamstrings, Muscle.glutes, Muscle.lowerBack},
  behind: [Props.barbellBehind(_inHand)],
  front: [Props.barEnd(_inHand)],
  track: _inHand,
  keys: const [
    Key(
      0,
      Pose(
        hip: Offset(-19, 35),
        lean: 64,
        nod: -22,
        hand: Reach(4.5, 13),
        foot: Reach(-2, Bones.ankle),
        footFar: Reach(1, Bones.ankle),
      ),
      effort: .55,
      cue: 'Push the floor away',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .2,
      Pose(
        hip: Offset(-15, 43),
        lean: 52,
        nod: -14,
        hand: Reach(4.2, 30),
        foot: Reach(-2, Bones.ankle),
        footFar: Reach(1, Bones.ankle),
      ),
      effort: 1,
      ease: Curves.easeOutCubic,
    ),
    Key(
      .42,
      Pose(
        hip: Offset(-.5, Bones.stand),
        lean: -3,
        hand: Reach(4.5, 47.5),
        foot: Reach(-2, Bones.ankle),
        footFar: Reach(1, Bones.ankle),
      ),
      effort: .8,
      cue: 'Stand tall',
      ease: Curves.linear,
    ),
    Key(
      .55,
      Pose(
        hip: Offset(-.5, Bones.stand),
        lean: -3,
        hand: Reach(4.5, 47.5),
        foot: Reach(-2, Bones.ankle),
        footFar: Reach(1, Bones.ankle),
      ),
      effort: .5,
      cue: 'Hips back, bar close',
      ease: Curves.easeInOutSine,
    ),
  ],
);

final _bench = MotionClip(
  id: 'bench_press',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-52, -5, 44, 80),
  muscles: {Muscle.chest, Muscle.triceps, Muscle.shoulders},
  behind: [Props.bench(left: -46, right: 4), Props.barbellBehind(_inHand)],
  front: [Props.barEnd(_inHand)],
  track: _inHand,
  keys: const [
    Key(
      0,
      Pose(
        hip: Offset(-3, 30.5),
        lean: -88,
        curl: -5,
        nod: 6,
        hand: Reach(-27, 62.5),
        foot: Reach(20, Bones.ankle),
        footFar: Reach(23, Bones.ankle),
      ),
      effort: .35,
      cue: 'Lower to the chest',
    ),
    Key(
      .5,
      Pose(
        hip: Offset(-3, 30.5),
        lean: -88,
        curl: -8,
        nod: 6,
        hand: Reach(-20.5, 40.5),
        foot: Reach(20, Bones.ankle),
        footFar: Reach(23, Bones.ankle),
      ),
      effort: .8,
      ease: Curves.linear,
    ),
    Key(
      .56,
      Pose(
        hip: Offset(-3, 30.5),
        lean: -88,
        curl: -8,
        nod: 6,
        hand: Reach(-20.5, 40.5),
        foot: Reach(20, Bones.ankle),
        footFar: Reach(23, Bones.ankle),
      ),
      effort: 1,
      cue: 'Press',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .9,
      Pose(
        hip: Offset(-3, 30.5),
        lean: -88,
        curl: -5,
        nod: 6,
        hand: Reach(-27, 62.7),
        foot: Reach(20, Bones.ankle),
        footFar: Reach(23, Bones.ankle),
      ),
      effort: .4,
    ),
  ],
);

final _curl = MotionClip(
  id: 'dumbbell_curl',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-34, -5, 34, 100),
  muscles: {Muscle.biceps, Muscle.forearms},
  front: [Props.dumbbells(near: true)],
  track: _inHand,
  keys: const [
    Key(
      0,
      Pose(
        hip: Offset(-1, Bones.stand),
        lean: 1,
        hand: Bend(-2, 10),
        handFar: Bend(6, 12),
        foot: Reach(-1.5, Bones.ankle),
        footFar: Reach(3, Bones.ankle),
      ),
      effort: .2,
      cue: 'Curl, elbows still',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .4,
      Pose(
        hip: Offset(-1, Bones.stand),
        lean: -2,
        hand: Bend(8, 138),
        handFar: Bend(8, 14),
        foot: Reach(-1.5, Bones.ankle),
        footFar: Reach(3, Bones.ankle),
      ),
      effort: 1,
      cue: 'Squeeze',
      ease: Curves.linear,
    ),
    Key(
      .5,
      Pose(
        hip: Offset(-1, Bones.stand),
        lean: -2,
        hand: Bend(8, 138),
        handFar: Bend(8, 14),
        foot: Reach(-1.5, Bones.ankle),
        footFar: Reach(3, Bones.ankle),
      ),
      effort: 1,
      cue: 'Lower slowly',
    ),
  ],
);

final _press = MotionClip(
  id: 'overhead_press',
  seconds: 3,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-46, -5, 46, 128),
  muscles: {Muscle.shoulders, Muscle.triceps},
  front: [Props.barbellFront()],
  keys: const [
    Key(
      0,
      Pose(
        hip: Offset(0, Bones.stand - .5),
        hand: Reach(15, 77, flip: true),
        foot: Reach(8.5, Bones.ankle),
      ),
      effort: .35,
      cue: 'Press overhead',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .4,
      Pose(
        hip: Offset(0, Bones.stand),
        shrug: 1.4,
        hand: Reach(16, 107.5, flip: true),
        foot: Reach(8.5, Bones.ankle),
      ),
      effort: 1,
      cue: 'Lock out',
      ease: Curves.linear,
    ),
    Key(
      .52,
      Pose(
        hip: Offset(0, Bones.stand),
        shrug: 1.4,
        hand: Reach(16, 107.5, flip: true),
        foot: Reach(8.5, Bones.ankle),
      ),
      effort: .8,
      cue: 'Lower to the collarbone',
    ),
  ],
);
