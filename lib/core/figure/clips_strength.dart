import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart';

import '../../domain/muscle.dart';
import '../theme/plates.dart';
import 'props.dart';
import 'rig.dart';

/// Barbell, dumbbell and kettlebell lifts.
final List<MotionClip> strengthClips = [
  _idle,
  _backSquat,
  _deadlift,
  _romanianDeadlift,
  _barbellRow,
  _hipThrust,
  _benchPress,
  _overheadPress,
  _inclinePress,
  _shoulderPress,
  _lateralRaise,
  _dumbbellCurl,
  _dumbbellRow,
  _splitSquat,
  _calfRaise,
  _gobletSquat,
  _kettlebellSwing,
];

// How the clips are made -----------------------------------------------------

/// Room for a standing athlete.
const _standing = Rect.fromLTRB(-38, -5, 38, 104);

/// Corrects a pose at moment [t] of the loop.
typedef _Fix = Pose Function(Pose pose, double t);

/// Turns a few key poses into one fluid movement.
///
/// The loop is sampled and every moment is blended with its neighbours, so no
/// joint changes speed at once: bodies have mass. After that [fix] may correct
/// each pose, to keep hands and feet exactly where they belong.
List<Key> _flow(List<Key> keys, {_Fix? fix}) {
  const n = 72;
  final rough = MotionClip(id: '', seconds: 1, keys: keys);
  final moments = [for (var i = 0; i < n; i++) rough.at(i / n)];
  var poses = [for (final (pose, _, _) in moments) pose];
  for (var pass = 0; pass < 4; pass++) {
    poses = [
      for (var i = 0; i < n; i++)
        Pose.lerp(
          Pose.lerp(poses[(i - 1) % n], poses[(i + 1) % n], .5),
          poses[i],
          .5,
        ),
    ];
  }
  return [
    for (final (i, (_, effort, cue)) in moments.indexed)
      Key(
        i / n,
        fix == null ? poses[i] : fix(poses[i], i / n),
        ease: Curves.linear,
        effort: effort,
        cue: cue,
      ),
  ];
}

Skeleton _solve(Pose pose) => Skeleton.solve(pose, FigureView.side);

/// Lets the arms hang straight down to a bar that travels in one line above
/// [x]. Plates on the bar come to rest on the floor.
_Fix _hangAbove(double x) => (pose, _) {
  const reach = 30.9;
  final shoulder = _solve(pose).shoulderNear;
  final dx = x - shoulder.dx;
  final y = shoulder.dy - math.sqrt(reach * reach - dx * dx);
  return pose.copyWith(hand: Reach(x, math.max(y, _plate)));
};

/// Radius of a full size plate, and so the height of a bar on the floor.
const _plate = 12.9;

/// Bends the path of a press: up from the chest at first, then back until the
/// weight is above the shoulders.
_Fix _upThenBack(Offset low, Offset high) => (pose, _) {
  final y = _solve(pose).hand.dy;
  final t = (y - low.dy) / (high.dy - low.dy);
  return pose.copyWith(hand: Reach(low.dx + (high.dx - low.dx) * t * t, y));
};

/// Standing in side view. Both feet stay flat, the far one a little ahead so
/// that it can be seen.
Pose _stand(
  Offset hip, {
  double lean = 0,
  double curl = 0,
  double nod = 0,
  double shrug = 0,
  Limb hand = const Bend(0),
  Limb? handFar,
}) => Pose(
  hip: hip,
  lean: lean,
  curl: curl,
  nod: nod,
  shrug: shrug,
  hand: hand,
  handFar: handFar,
  foot: const Reach(-3, Bones.ankle),
  footFar: const Reach(.5, Bones.ankle),
);

/// Standing in front view, feet under the hips.
Pose _face(Limb hand, {double hip = 50.75, double shrug = 0}) => Pose(
  hip: Offset(0, hip),
  shrug: shrug,
  hand: hand,
  foot: const Reach(8.5, Bones.ankle),
);

Offset _inHand(Skeleton b) => b.hand;

// Barbell --------------------------------------------------------------------

final _idle = MotionClip(
  id: 'idle',
  seconds: 3.6,
  stage: const Rect.fromLTRB(-34, -5, 34, 100),
  keys: [
    Key(
      0,
      _stand(
        const Offset(-1, Bones.stand),
        lean: 1,
        hand: const Bend(6, 12),
        handFar: const Bend(14, 14),
      ),
    ),
    Key(
      .5,
      _stand(
        const Offset(-1, Bones.stand - .4),
        lean: 2,
        nod: 1.5,
        shrug: .8,
        hand: const Bend(8, 15),
        handFar: const Bend(16, 17),
      ),
    ),
  ],
);

/// The bar rests on the upper back.
Offset _onBack(Skeleton b) => b.shoulder - b.ahead * 5.4 - b.up * 1.4;

/// Moves the body under the bar, so that the bar stays above the middle of the
/// foot, and puts the hands on it.
Pose _underBar(Pose pose, double _) {
  const middle = -1.0;
  final bar = _onBack(_solve(pose));
  return pose.copyWith(
    hip: pose.hip.translate(middle - bar.dx, 0),
    hand: Reach(middle, bar.dy, flip: true),
  );
}

final _backSquat = MotionClip(
  id: 'back_squat',
  seconds: 3.4,
  stage: _standing,
  muscles: const {Muscle.quads, Muscle.glutes},
  behind: [_weights(Props.barbellBehind(_onBack))],
  front: [Props.barEnd(_onBack)],
  track: _onBack,
  keys: _flow(fix: _underBar, [
    Key(
      0,
      _stand(const Offset(0, 50.4), lean: 6),
      effort: .25,
      cue: 'Brace and sit down',
      ease: Curves.easeInSine,
    ),
    Key(
      .24,
      _stand(const Offset(0, 38), lean: 30, nod: -12),
      effort: .5,
      ease: Curves.easeOutSine,
    ),
    Key(
      .46,
      _stand(const Offset(0, 24), lean: 42, nod: -20),
      effort: .85,
      cue: 'Drive up',
      ease: Curves.linear,
    ),
    Key(
      .52,
      _stand(const Offset(0, 24), lean: 42, nod: -20),
      effort: 1,
      ease: Curves.easeInQuad,
    ),
    Key(
      .68,
      _stand(const Offset(0, 38), lean: 32, nod: -14),
      effort: 1,
      ease: Curves.easeOutQuad,
    ),
    Key(.87, _stand(const Offset(0, 50.6), lean: 5), effort: .35),
  ]),
);

final _deadlift = MotionClip(
  id: 'deadlift',
  seconds: 3.6,
  stage: _standing,
  muscles: const {Muscle.hamstrings, Muscle.glutes, Muscle.lowerBack},
  behind: [_puff, _weights(Props.barbellBehind(_inHand))],
  front: [Props.barEnd(_inHand)],
  track: _inHand,
  keys: _flow(fix: _hangAbove(4.5), [
    Key(
      0,
      _stand(const Offset(-18, 33.5), lean: 66, curl: -2, nod: -20),
      effort: .5,
      cue: 'Push the floor away',
      ease: Curves.linear,
    ),
    Key(
      .07,
      _stand(const Offset(-18, 33.5), lean: 66, curl: -2, nod: -20),
      effort: .9,
      ease: Curves.easeInQuad,
    ),
    Key(
      .25,
      _stand(const Offset(-15.5, 45.5), lean: 59, curl: -2, nod: -16),
      effort: 1,
      ease: Curves.easeOutQuad,
    ),
    Key(
      .42,
      _stand(const Offset(.4, 50.6), lean: -4),
      effort: .8,
      cue: 'Stand tall',
      ease: Curves.linear,
    ),
    Key(
      .55,
      _stand(const Offset(0, 50.6), lean: -3),
      effort: .5,
      cue: 'Hips back, bar close',
      ease: Curves.easeInSine,
    ),
    Key(
      .74,
      _stand(const Offset(-15, 46), lean: 58, curl: -2, nod: -16),
      effort: .6,
      ease: Curves.easeInSine,
    ),
    // The plates land, the body sinks a little further and braces again.
    Key(
      .89,
      _stand(const Offset(-18.3, 32.6), lean: 66.5, curl: -1, nod: -19),
      effort: .3,
    ),
    Key(
      .98,
      _stand(const Offset(-18, 33.5), lean: 66, curl: -2, nod: -20),
      effort: .45,
    ),
  ]),
);

final _romanianDeadlift = MotionClip(
  id: 'romanian_deadlift',
  seconds: 3.6,
  stage: _standing,
  muscles: const {Muscle.hamstrings, Muscle.glutes},
  behind: [_weights(Props.barbellBehind(_inHand))],
  front: [Props.barEnd(_inHand)],
  track: _inHand,
  keys: _flow(fix: _hangAbove(4), [
    Key(
      0,
      _stand(const Offset(-.3, 50.5), lean: -2),
      effort: .3,
      cue: 'Push your hips back',
    ),
    Key(
      .45,
      _stand(const Offset(-17.5, 46), lean: 84, curl: -4, nod: -12),
      effort: .9,
      cue: 'Drive your hips forward',
      ease: Curves.linear,
    ),
    Key(
      .52,
      _stand(const Offset(-17.5, 46), lean: 84, curl: -4, nod: -12),
      effort: 1,
      ease: Curves.easeInOutCubic,
    ),
    Key(.84, _stand(const Offset(.3, 50.6), lean: -3), effort: .6),
  ]),
);

Pose _bentOver(double lean, Limb hand) =>
    _stand(const Offset(-15.5, 45), lean: lean, nod: -14, hand: hand);

final _barbellRow = MotionClip(
  id: 'barbell_row',
  seconds: 3,
  stage: const Rect.fromLTRB(-36, -5, 36, 96),
  muscles: const {Muscle.lats, Muscle.biceps},
  behind: [_weights(Props.barbellBehind(_inHand))],
  front: [Props.barEnd(_inHand)],
  track: _inHand,
  keys: _flow([
    Key(
      0,
      _bentOver(54, const Reach(4.6, 28.6)),
      effort: .35,
      cue: 'Pull to your belly',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .33,
      _bentOver(51, const Reach(-2.4, 46.2)),
      effort: 1,
      cue: 'Squeeze your back',
      ease: Curves.linear,
    ),
    Key(
      .5,
      _bentOver(51, const Reach(-2.4, 46.2)),
      effort: .9,
      cue: 'Lower with control',
    ),
    Key(.93, _bentOver(54, const Reach(4.6, 28.6)), effort: .35),
  ]),
);

/// The bar lies in the crease of the hips, wherever the thighs point.
Offset _onHips(Skeleton b) {
  final thigh = b.knee - b.hip;
  final n = b.ahead + Offset(-thigh.dy, thigh.dx) / thigh.distance;
  return b.hip + n * (2 * 8.2 / n.distanceSquared);
}

/// Rolls the upper back over the edge of the bench and keeps the hands on the
/// bar.
Pose _overBench(Pose pose, double _) {
  const edge = Offset(-19, 20.5);
  final a = pose.lean * math.pi / 180;
  final up = Offset(math.sin(a), math.cos(a));
  final hinged = pose.copyWith(hip: edge + Offset(up.dy, -up.dx) * 6 - up * 20);
  final bar = _onHips(_solve(hinged));
  return hinged.copyWith(hand: Reach(bar.dx, bar.dy));
}

/// Shoulders on the bench, feet planted. [_overBench] finds the hips and hands.
Pose _bridge(double lean, {required double nod}) => Pose(
  hip: Offset.zero,
  lean: lean,
  nod: nod,
  hand: const Bend(0),
  foot: const Reach(24, Bones.ankle),
  footFar: const Reach(27, Bones.ankle),
);

final _hipThrust = MotionClip(
  id: 'hip_thrust',
  seconds: 3,
  stage: const Rect.fromLTRB(-48, -5, 41, 66),
  muscles: const {Muscle.glutes, Muscle.hamstrings},
  behind: [
    Props.bench(left: -37.5, right: -18.5, top: 20.5),
    _weights(Props.barbellBehind(_onHips)),
  ],
  middle: [_barPad],
  front: [Props.barEnd(_onHips)],
  track: _onHips,
  keys: _flow(fix: _overBench, [
    Key(
      0,
      _bridge(-53, nod: 8),
      effort: .45,
      cue: 'Push through your heels',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .32,
      _bridge(-92, nod: 28),
      effort: 1,
      cue: 'Squeeze at the top',
      ease: Curves.linear,
    ),
    Key(.51, _bridge(-92, nod: 28), effort: 1, cue: 'Lower slowly'),
    Key(.94, _bridge(-53, nod: 8), effort: .4),
  ]),
);

const _atChest = Offset(-17.8, 39);
const _aboveChest = Offset(-27, 61.2);

Pose _lying(Offset hand, {double arch = -5}) => Pose(
  hip: const Offset(-3, 30.5),
  lean: -88,
  curl: arch,
  nod: 6,
  hand: Reach(hand.dx, hand.dy),
  foot: const Reach(20, Bones.ankle),
  footFar: const Reach(23, Bones.ankle),
);

final _benchPress = MotionClip(
  id: 'bench_press',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-54, -5, 39, 80),
  muscles: const {Muscle.chest, Muscle.triceps, Muscle.shoulders},
  behind: [
    Props.bench(left: -46, right: 4),
    _weights(Props.barbellBehind(_inHand)),
  ],
  front: [Props.barEnd(_inHand)],
  track: _inHand,
  keys: _flow(fix: _upThenBack(_atChest, _aboveChest), [
    Key(0, _lying(_aboveChest), effort: .35, cue: 'Lower to your chest'),
    Key(
      .46,
      _lying(_atChest, arch: -8),
      effort: .85,
      cue: 'Push the bar up',
      ease: Curves.linear,
    ),
    Key(
      .53,
      _lying(_atChest, arch: -8),
      effort: 1,
      ease: Curves.easeInOutCubic,
    ),
    Key(.87, _lying(_aboveChest), effort: .4),
  ]),
);

final _overheadPress = MotionClip(
  id: 'overhead_press',
  seconds: 3.2,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-44, -5, 44, 127),
  muscles: const {Muscle.shoulders, Muscle.triceps},
  front: [_weights(Props.barbellFront(radius: 11)), _fists],
  keys: _flow([
    Key(
      0,
      _face(const Reach(17, 77.8, flip: true), hip: 50.5),
      effort: .4,
      cue: 'Chin back, press up',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .36,
      _face(const Reach(17, 106.6, flip: true), shrug: 1.2),
      effort: 1,
      cue: 'Head through, lock out',
      ease: Curves.linear,
    ),
    Key(
      .54,
      _face(const Reach(17, 106.6, flip: true), shrug: 1.2),
      effort: .8,
      cue: 'Lower to your collarbone',
    ),
    Key(.92, _face(const Reach(17, 77.8, flip: true), hip: 50.5), effort: .4),
  ]),
);

// Dumbbells ------------------------------------------------------------------

const _atShoulder = Offset(-9.5, 47.6);
const _aboveShoulder = Offset(-18.6, 73.3);

Pose _reclined(Offset hand) => Pose(
  hip: const Offset(0, 29),
  lean: -54,
  nod: 2,
  hand: Reach(hand.dx, hand.dy),
  foot: const Reach(21, Bones.ankle),
  footFar: const Reach(24, Bones.ankle),
);

final _inclinePress = MotionClip(
  id: 'incline_press',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-46, -5, 40, 84),
  muscles: const {Muscle.chest, Muscle.shoulders, Muscle.triceps},
  behind: [_inclineBench],
  front: [_weights(Props.dumbbells(r: 5))],
  track: _inHand,
  keys: _flow(fix: _upThenBack(_atShoulder, _aboveShoulder), [
    Key(
      0,
      _reclined(_aboveShoulder),
      effort: .35,
      cue: 'Lower to your upper chest',
    ),
    Key(
      .46,
      _reclined(_atShoulder),
      effort: .9,
      cue: 'Press up and back',
      ease: Curves.linear,
    ),
    Key(.53, _reclined(_atShoulder), effort: 1, ease: Curves.easeInOutCubic),
    Key(.87, _reclined(_aboveShoulder), effort: .45),
  ]),
);

final _shoulderPress = MotionClip(
  id: 'shoulder_press',
  seconds: 3,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-44, -5, 44, 121),
  muscles: const {Muscle.shoulders, Muscle.triceps},
  middle: [_weights(_dumbbell()), _weights(_dumbbell(far: true))],
  keys: _flow([
    // The two angles add up to 180: the forearms stay vertical all the way.
    Key(
      0,
      _face(const Bend(66, 114)),
      effort: .4,
      cue: 'Press up and in',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .36,
      _face(const Bend(167, 14), shrug: 1.2),
      effort: 1,
      cue: 'Ribs down, stand tall',
      ease: Curves.linear,
    ),
    Key(
      .53,
      _face(const Bend(167, 14), shrug: 1.2),
      effort: .8,
      cue: 'Lower to your ears',
    ),
    Key(.94, _face(const Bend(66, 114)), effort: .4),
  ]),
);

final _lateralRaise = MotionClip(
  id: 'lateral_raise',
  seconds: 3,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-47, -5, 47, 104),
  muscles: const {Muscle.shoulders},
  front: [_weights(_hexDumbbells)],
  keys: _flow([
    Key(0, _face(const Bend(5, 7)), effort: .2, cue: 'Lead with your elbows'),
    Key(
      .34,
      _face(const Bend(87, 3), shrug: .8),
      effort: 1,
      cue: 'Stop at shoulder height',
      ease: Curves.linear,
    ),
    Key(
      .5,
      _face(const Bend(87, 3), shrug: .8),
      effort: 1,
      cue: 'Lower slowly',
    ),
    Key(.95, _face(const Bend(5, 7)), effort: .2),
  ]),
);

Pose _curling(double lean, Limb hand) => _stand(
  const Offset(-1, Bones.stand),
  lean: lean,
  hand: hand,
  handFar: const Bend(10, 12),
);

final _dumbbellCurl = MotionClip(
  id: 'dumbbell_curl',
  seconds: 2.8,
  stage: _standing,
  muscles: const {Muscle.biceps, Muscle.forearms},
  behind: [_weights(Props.dumbbells(near: false, far: true))],
  front: [_weights(Props.dumbbells())],
  track: _inHand,
  keys: _flow([
    Key(
      0,
      _curling(1, const Bend(-2, 10)),
      effort: .2,
      cue: 'Keep your elbow still',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .36,
      _curling(-2, const Bend(7, 138)),
      effort: 1,
      cue: 'Squeeze at the top',
      ease: Curves.linear,
    ),
    Key(.52, _curling(-2, const Bend(7, 138)), effort: 1, cue: 'Lower slowly'),
    Key(.95, _curling(1, const Bend(-2, 10)), effort: .2),
  ]),
);

/// One hand and knee on the bench, the other foot beside it.
Pose _onBench(double lean, Limb hand) => Pose(
  hip: const Offset(-10, 48.5),
  lean: lean,
  curl: -3,
  nod: -12,
  hand: hand,
  handFar: const Reach(17, 24.3),
  foot: const Reach(-17, Bones.ankle),
  footFar: const Reach(-25.8, 24.5),
  toeFar: 155,
);

final _dumbbellRow = MotionClip(
  id: 'dumbbell_row',
  seconds: 2.9,
  stage: const Rect.fromLTRB(-42, -5, 39, 82),
  muscles: const {Muscle.lats, Muscle.biceps},
  behind: [Props.bench(left: -27, right: 26, top: 22)],
  middle: [_weights(_dumbbell())],
  track: _inHand,
  keys: _flow([
    Key(
      0,
      _onBench(79.5, const Reach(13.8, 22.4)),
      effort: .3,
      cue: 'Pull to your hip',
      ease: Curves.easeInQuad,
    ),
    Key(
      .17,
      _onBench(78, const Reach(5, 33)),
      effort: .8,
      ease: Curves.easeOutQuad,
    ),
    Key(
      .34,
      _onBench(76.8, const Reach(1.5, 46)),
      effort: 1,
      cue: 'Elbow past your back',
      ease: Curves.linear,
    ),
    Key(
      .51,
      _onBench(76.8, const Reach(1.5, 46)),
      effort: 1,
      cue: 'Lower until it hangs',
      ease: Curves.easeInSine,
    ),
    Key(
      .72,
      _onBench(78, const Reach(5, 33)),
      effort: .6,
      ease: Curves.easeOutSine,
    ),
    Key(.91, _onBench(79.5, const Reach(13.8, 22.4)), effort: .3),
  ]),
);

Pose _split(Offset hip, double lean) => Pose(
  hip: hip,
  lean: lean,
  nod: -lean * .5,
  hand: const Bend(-3, 3),
  foot: const Reach(12, Bones.ankle),
  footFar: const Reach(-30, 22.2),
  toeFar: 160,
);

final _splitSquat = MotionClip(
  id: 'split_squat',
  seconds: 3.3,
  stage: const Rect.fromLTRB(-46, -5, 30, 104),
  muscles: const {Muscle.quads, Muscle.glutes},
  behind: [Props.bench(left: -43, right: -24, top: 20)],
  middle: [_weights(_dumbbell())],
  keys: _flow([
    Key(
      0,
      _split(const Offset(1.5, 48.7), 8),
      effort: .3,
      cue: 'Drop your back knee',
    ),
    Key(
      .46,
      _split(const Offset(-6.3, 28), 15),
      effort: .85,
      cue: 'Push through the front foot',
      ease: Curves.linear,
    ),
    Key(
      .52,
      _split(const Offset(-6.3, 28), 15),
      effort: 1,
      ease: Curves.easeInOutCubic,
    ),
    Key(.87, _split(const Offset(1.8, 48.9), 7), effort: .4),
  ]),
);

/// Rolls the foot over its ball on the edge of the block. Straight legs carry
/// the body up with it.
Pose _overToes(Pose pose, double _) {
  const ball = Offset(8, 6.5);
  final a = pose.toe * math.pi / 180;
  final ankle =
      ball +
      Offset(
        4 * math.sin(a) - 5.5 * math.cos(a),
        4 * math.cos(a) + 5.5 * math.sin(a),
      );
  final x = ball.dx - .8;
  final dx = x - ankle.dx;
  return pose.copyWith(
    hip: Offset(x, ankle.dy + math.sqrt(46.9 * 46.9 - dx * dx)),
    foot: Reach(ankle.dx, ankle.dy),
    footFar: Reach(ankle.dx + 3, ankle.dy),
  );
}

/// Heels down or up. [_overToes] finds the rest.
Pose _tiptoe(double toe) => Pose(
  hip: Offset.zero,
  lean: 1,
  hand: const Bend(0, 3),
  foot: const Bend(0),
  toe: toe,
);

final _calfRaise = MotionClip(
  id: 'calf_raise',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-31, -5, 45, 113),
  muscles: const {Muscle.calves},
  middle: [_weights(_dumbbell())],
  front: [Props.block(left: 4.5, right: 28, top: 6.5)],
  keys: _flow(fix: _overToes, [
    Key(
      0,
      _tiptoe(-24),
      effort: .35,
      cue: 'Rise onto your toes',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .28,
      _tiptoe(44),
      effort: 1,
      cue: 'Pause at the top',
      ease: Curves.linear,
    ),
    Key(.5, _tiptoe(44), effort: 1, cue: 'Let your heels drop'),
    Key(.9, _tiptoe(-24), effort: .35),
  ]),
);

// Kettlebell -----------------------------------------------------------------

/// The arms are fixed to the chest, so they turn with it.
Pose _goblet(Offset hip, double lean) =>
    _stand(hip, lean: lean, nod: -lean * .5, hand: Bend(27 - lean, 134.5));

final _gobletSquat = MotionClip(
  id: 'goblet_squat',
  seconds: 3.4,
  stage: _standing,
  muscles: const {Muscle.quads, Muscle.glutes},
  middle: [_weights(Props.kettlebell(upright: true))],
  keys: _flow([
    Key(
      0,
      _goblet(const Offset(-.8, 50.4), 4),
      effort: .25,
      cue: 'Sit straight down',
      ease: Curves.easeInSine,
    ),
    Key(
      .24,
      _goblet(const Offset(-11, 37), 14),
      effort: .55,
      ease: Curves.easeOutSine,
    ),
    Key(
      .46,
      _goblet(const Offset(-15, 22.5), 21),
      effort: .85,
      cue: 'Chest up, push the floor',
      ease: Curves.linear,
    ),
    Key(
      .53,
      _goblet(const Offset(-15, 22.5), 21),
      effort: 1,
      ease: Curves.easeInQuad,
    ),
    Key(
      .69,
      _goblet(const Offset(-11, 37), 15),
      effort: 1,
      ease: Curves.easeOutQuad,
    ),
    Key(.88, _goblet(const Offset(-.6, 50.6), 3), effort: .35),
  ]),
);

/// The arms are a pendulum: the hips start the swing and the bell finishes it.
Pose _pendulum(Pose pose, double t) =>
    pose.copyWith(hand: Bend(21.5 - 66.5 * math.cos(t * 2 * math.pi), 2));

Offset _bell(Skeleton b) {
  final arm = b.hand - b.elbow;
  return b.hand + arm / arm.distance * 7.4;
}

final _kettlebellSwing = MotionClip(
  id: 'kettlebell_swing',
  seconds: 1.7,
  stage: const Rect.fromLTRB(-34, -5, 48, 104),
  muscles: const {Muscle.glutes, Muscle.hamstrings},
  behind: [_weights(Props.kettlebell())],
  middle: [_maskThigh],
  front: [_unmask],
  track: _bell,
  keys: _flow(fix: _pendulum, [
    Key(
      0,
      _stand(const Offset(-17.5, 44.5), lean: 62, nod: -24),
      effort: 1,
      cue: 'Snap your hips',
    ),
    Key(
      .27,
      _stand(const Offset(.8, 50.7), lean: -5),
      effort: .8,
      ease: Curves.linear,
    ),
    Key(
      .38,
      _stand(const Offset(.6, 50.7), lean: -5),
      effort: .5,
      cue: 'Let the bell float',
      ease: Curves.linear,
    ),
    Key(.73, _stand(const Offset(.4, 50.7), lean: -4), effort: .2),
  ]),
);

// Equipment ------------------------------------------------------------------

/// Weights take the colour of the role's plate. White would vanish against the
/// athlete or the page, so white weights are toned down to bare iron.
PropPainter _weights(PropPainter prop) => (canvas, p) {
  if (p.style.plate != Plate.white) return prop(canvas, p);
  canvas.saveLayer(
    const Rect.fromLTRB(-60, -10, 60, 130),
    Paint()
      ..colorFilter = const ColorFilter.mode(
        Color(0xFF8A939E),
        BlendMode.modulate,
      ),
  );
  prop(canvas, p);
  canvas.restore();
};

/// A dumbbell seen from the side, square to the forearm that carries it. The
/// far one is darker in side view.
PropPainter _dumbbell({bool far = false}) => (canvas, p) {
  final b = p.body;
  final (hand, elbow) = far ? (b.handFar, b.elbowFar) : (b.hand, b.elbow);
  final color = p.style.plate.fill;
  final dim = far && b.view == FigureView.side;
  final heads = Props.fill(
    dim ? Color.lerp(color, const Color(0xFF000000), .35)! : color,
  );
  canvas.save();
  canvas.translate(hand.dx, hand.dy);
  canvas.rotate((hand - elbow).direction + math.pi / 2);
  canvas.drawLine(
    const Offset(-4, 0),
    const Offset(4, 0),
    Props.stroke(p.style.steel, 1.5),
  );
  for (final x in const [-5.6, 5.6]) {
    canvas.drawRRect(Props.box(x - 2, -4.3, x + 2, 4.3), heads);
  }
  canvas.restore();
};

/// Fists closed around a bar that is drawn over the arms.
void _fists(Canvas canvas, PropContext p) {
  final skin = Props.fill(p.style.near);
  canvas.drawCircle(p.body.hand, 2.5, skin);
  canvas.drawCircle(p.body.handFar, 2.5, skin);
}

/// Dumbbells seen end on from the front, turning with the arms.
void _hexDumbbells(Canvas canvas, PropContext p) {
  final b = p.body;
  for (final (hand, elbow) in [(b.handFar, b.elbowFar), (b.hand, b.elbow)]) {
    final arm = (hand - elbow).direction;
    final hex = Path()
      ..addPolygon([
        for (var i = 0; i < 6; i++)
          hand + Offset.fromDirection(arm + (i + .5) * math.pi / 3, 4.8),
      ], true);
    canvas.drawPath(hex, Props.fill(p.style.plate.fill));
    canvas.drawCircle(hand, 1.6, Props.fill(p.style.steel));
  }
}

/// Chalk puffs from under the plates as the deadlift lands.
void _puff(Canvas canvas, PropContext p) {
  const landing = .882;
  const length = .115;
  final t = (p.phase - landing) / length;
  if (t <= 0 || t >= 1) return;
  final out = Curves.easeOutCubic.transform(t);
  final chalk = Props.fill(p.style.steel.withValues(alpha: .7 * (1 - t)));
  for (final side in const [-1.0, 1.0]) {
    for (final (far, high, r) in const [
      (8.0, 1.1, 1.7),
      (12.0, .6, 1.2),
      (11.0, 3.2, .8),
    ]) {
      canvas.drawCircle(
        Offset(p.body.hand.dx + side * (6 + far * out), high * (.4 + out)),
        r * (1 - .6 * t),
        chalk,
      );
    }
  }
}

/// A foam pad between the bar and the hips.
void _barPad(Canvas canvas, PropContext p) =>
    canvas.drawCircle(_onHips(p.body), 3.8, Props.fill(p.style.padTop));

/// An adjustable bench with its back raised.
void _inclineBench(Canvas canvas, PropContext p) {
  final b = p.body;
  final steel = Props.stroke(p.style.steelDark, 2.2);
  canvas.drawLine(const Offset(-32, 1.1), const Offset(11, 1.1), steel);
  canvas.drawLine(const Offset(3, 1.1), const Offset(3, 19), steel);
  canvas.drawLine(const Offset(-14, 1.1), const Offset(-26, 34), steel);

  void pad(double length, double top) {
    canvas.drawRRect(
      Props.box(0, top, length, top + 5, 2),
      Props.fill(p.style.pad),
    );
    canvas.drawRRect(
      Props.box(0, top, length, top + 1.6, 1),
      Props.fill(p.style.padTop),
    );
  }

  canvas.save();
  canvas.translate(b.hip.dx, b.hip.dy);
  canvas.save();
  canvas.rotate(b.up.direction);
  canvas.translate(-2, 0);
  pad(45, 6);
  canvas.restore();
  canvas.scale(1, -1);
  canvas.translate(-4, 0);
  pad(18, 5.7);
  canvas.restore();
}

/// Hides the near arm where it passes behind the near thigh, until [_unmask].
///
/// In a swing the arms go between the legs, but the rig draws the near arm
/// last. This runs just before the arm, [_unmask] just after it.
void _maskThigh(Canvas canvas, PropContext p) {
  final b = p.body;
  final a = b.hipNear;
  final k = b.knee;
  canvas.save();
  if (b.hand.dx > a.dx + 11) return;
  final side = (k - a).direction + math.pi / 2;
  canvas.clipPath(
    Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTRB(-200, -200, 200, 200))
      ..addArc(Rect.fromCircle(center: a, radius: 6.2), side, math.pi)
      ..arcTo(
        Rect.fromCircle(center: k, radius: 4.7),
        side + math.pi,
        math.pi,
        false,
      )
      ..close(),
  );
}

void _unmask(Canvas canvas, PropContext p) => canvas.restore();
