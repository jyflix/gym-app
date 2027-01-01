import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart';

import '../../domain/muscle.dart';
import '../theme/plates.dart';
import 'props.dart';
import 'rig.dart';

/// Bodyweight and cardio movements.
final List<MotionClip> bodyweightClips = [
  _pushUp,
  _plank,
  _mountainClimber,
  _pullUp,
  _dip,
  _legRaise,
  _sitUp,
  _gluteBridge,
  _jumpingJack,
  _jumpRope,
  _boxJump,
  _burpee,
  _walkingLunge,
  _run,
  _walk,
];

// ---------------------------------------------------------------------------
// On hands and toes
// ---------------------------------------------------------------------------

const _floorWork = Rect.fromLTRB(-55, -6, 50, 54);

/// The ankle of someone up on their toes at the far end of a push-up.
const _tipped = Offset(-46.5, 10.2);

/// Hands flat on the floor, a little behind the shoulders.
const _palm = Reach(18.4, 2.5);
const _palmFar = Reach(22, 2.5);

/// The whole body as one rigid board, raised [tilt] degrees around the toes.
Pose _board(
  double tilt, {
  double nod = -18,
  Limb hand = _palm,
  Limb handFar = _palmFar,
}) => Pose(
  hip: _tipped + _dir(tilt) * (Bones.thigh + Bones.shin),
  lean: 90 - tilt,
  nod: nod,
  hand: hand,
  handFar: handFar,
  foot: Bend(tilt - 90),
  footFar: Bend(tilt - 91.2),
  toe: 74,
  toeFar: 79,
);

final _pushUp = MotionClip(
  id: 'push_up',
  seconds: 2.6,
  stage: _floorWork,
  muscles: const {Muscle.chest, Muscle.triceps},
  keys: _flow([
    Key(0, _board(18.5), effort: .3, cue: 'One straight line'),
    Key(.06, _board(18.5), effort: .3),
    Key(.26, _board(9.5), effort: .6),
    Key(.46, _board(.3), effort: .9),
    Key(.53, _board(.3), effort: 1, cue: 'Push the floor away'),
    Key(.66, _board(9.5), effort: .95),
    Key(.84, _board(18.5), effort: .4),
  ]),
);

/// On the forearms. Only the breath moves.
Pose _forearms(double tilt, double nod) => _board(
  tilt,
  nod: nod,
  hand: const Reach(40, 2.5),
  handFar: const Reach(43, 2.5),
);

final _plank = MotionClip(
  id: 'plank',
  seconds: 4,
  stage: _floorWork,
  muscles: const {Muscle.abs},
  keys: _flow([
    Key(0, _forearms(6.4, -18), effort: .7, cue: 'Squeeze and breathe'),
    Key(.5, _forearms(6.8, -15), effort: 1),
  ]),
);

const _climberOut = Reach(-45.5, 10.2);

final _mountainClimber = MotionClip(
  id: 'mountain_climber',
  seconds: .84,
  stage: _floorWork,
  muscles: const {Muscle.abs, Muscle.shoulders, Muscle.quads},
  keys: _flow(
    _switchLegs(const [
      Key(
        0,
        Pose(
          hip: Offset(-2.5, 28.5),
          lean: 79,
          nod: -24,
          hand: _palm,
          handFar: _palmFar,
          foot: _climberOut,
          footFar: Reach(-3, 12.5),
          toe: 74,
          toeFar: 60,
        ),
        effort: 1,
        cue: 'Drive your knees in',
      ),
      Key(
        .16,
        Pose(
          hip: Offset(-2.5, 28.8),
          lean: 79.6,
          nod: -24,
          hand: _palm,
          handFar: _palmFar,
          foot: _climberOut,
          footFar: Reach(-3.5, 12.5),
          toe: 74,
          toeFar: 60,
        ),
        effort: .8,
      ),
      // Both feet in the air. The leg that kicks back is the quicker one.
      Key(
        .42,
        Pose(
          hip: Offset(-2.5, 32.8),
          lean: 89,
          nod: -32,
          hand: _palm,
          handFar: _palmFar,
          foot: Reach(-33, 14.5),
          footFar: Reach(-24, 12.5),
          toe: 70,
          toeFar: 70,
        ),
        effort: .6,
      ),
      Key(
        .58,
        Pose(
          hip: Offset(-2.5, 32.6),
          lean: 88.5,
          nod: -32,
          hand: _palm,
          handFar: _palmFar,
          foot: Reach(-15, 15.5),
          footFar: Reach(-38, 11.3),
          toe: 63,
          toeFar: 74,
        ),
        effort: .7,
      ),
      Key(
        .84,
        Pose(
          hip: Offset(-2.5, 28.3),
          lean: 78.6,
          nod: -24,
          hand: _palm,
          handFar: _palmFar,
          foot: Reach(-2.5, 12.8),
          footFar: _climberOut,
          toe: 58,
          toeFar: 74,
        ),
        effort: .95,
      ),
    ]),
  ),
);

/// A whole loop from the keys of one switch: the legs trade places and do it
/// again. Unlike [MotionClip.stride] it leaves the hands where they are.
List<Key> _switchLegs(List<Key> keys) => [
  for (final k in keys) Key(k.at / 2, k.pose, effort: k.effort, cue: k.cue),
  for (final Key(:at, :pose, :effort) in keys)
    Key(
      .5 + at / 2,
      pose.copyWith(
        foot: pose.footFar,
        footFar: pose.foot,
        toe: pose.toeFar,
        toeFar: pose.toe,
      ),
      effort: effort,
    ),
];

// ---------------------------------------------------------------------------
// On the bars
// ---------------------------------------------------------------------------

const _pullUpBar = 112.0;

Pose _hang(double hip, {double shrug = 0, double legs = 2}) => Pose(
  hip: Offset(0, hip),
  shrug: shrug,
  hand: const Reach(17, _pullUpBar, flip: true),
  foot: Bend(legs),
);

final _pullUp = MotionClip(
  id: 'pull_up',
  seconds: 3.2,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-42, -5, 42, 138),
  muscles: const {Muscle.lats, Muscle.biceps},
  behind: [_pullUpRack],
  keys: _flow([
    Key(0, _hang(54.3, shrug: 2), effort: .25, cue: 'Pull your elbows down'),
    // The shoulder blades go first, on straight arms.
    Key(.04, _hang(55.2, shrug: 1.1), effort: .45),
    Key(.08, _hang(56.3, shrug: .2), effort: .6),
    Key(.22, _hang(69), effort: .95),
    Key(
      .38,
      _hang(82.6, shrug: -1, legs: 1),
      effort: 1,
      cue: 'Chin over the bar',
    ),
    Key(.46, _hang(82.6, shrug: -1, legs: 1), effort: .9),
    Key(.66, _hang(70), effort: .7, cue: 'Lower all the way'),
    Key(.9, _hang(54.3, shrug: 2), effort: .25),
  ]),
);

void _pullUpRack(Canvas canvas, PropContext p) {
  for (final x in const [-36.0, 36.0]) {
    _post(canvas, p, x, _pullUpBar);
  }
  _bar(canvas, p, -36, 36, _pullUpBar, grips: const [-17, 17]);
}

/// An upright on a foot plate.
void _post(Canvas canvas, PropContext p, double x, double top) {
  final steel = Props.stroke(p.style.steelDark, 2.6);
  canvas.drawLine(Offset(x, 1.3), Offset(x, top), steel);
  canvas.drawLine(Offset(x - 3.8, 1.3), Offset(x + 3.8, 1.3), steel);
}

/// A level bar with tape around each of the [grips].
void _bar(
  Canvas canvas,
  PropContext p,
  double left,
  double right,
  double y, {
  required List<double> grips,
}) {
  canvas.drawLine(
    Offset(left, y),
    Offset(right, y),
    Props.stroke(p.style.steel, 2.6),
  );
  final tape = Props.fill(p.style.band);
  for (final x in grips) {
    canvas.drawRect(Rect.fromLTRB(x - 6, y - 1.3, x + 6, y + 1.3), tape);
  }
}

const _dipBar = 46.0;
const _dipGrip = Reach(7, _dipBar + 1.2);
const _dipGripFar = Reach(10, _dipBar + 4.2);

const _dipTop = Pose(
  hip: Offset(4.5, 53),
  lean: 8,
  nod: -4,
  hand: _dipGrip,
  handFar: _dipGripFar,
  foot: Bend(-12, 90),
  footFar: Bend(-8, 82),
  toe: 120,
);

/// Upper arms level with the floor, chest forward.
const _dipBottom = Pose(
  hip: Offset(4, 38.5),
  lean: 28,
  nod: -16,
  hand: _dipGrip,
  handFar: _dipGripFar,
  foot: Bend(-20, 98),
  footFar: Bend(-16, 90),
  toe: 128,
);

final _dip = MotionClip(
  id: 'dip',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-46, -5, 46, 107),
  muscles: const {Muscle.triceps, Muscle.chest},
  behind: [_dipStation],
  middle: [_dipBarNear],
  keys: _flow(const [
    Key(0, _dipTop, effort: .3, cue: 'Lower with control'),
    Key(.46, _dipBottom, effort: .9),
    Key(.53, _dipBottom, effort: 1, cue: 'Press to straight arms'),
    Key(.84, _dipTop, effort: .4),
  ]),
);

/// The posts and the far bar. The athlete is between the bars.
void _dipStation(Canvas canvas, PropContext p) {
  for (final x in const [-39.0, 39.0]) {
    _post(canvas, p, x, _dipBar);
  }
  canvas.drawLine(
    const Offset(-37, _dipBar + 3),
    const Offset(37, _dipBar + 3),
    Props.stroke(p.style.steelDark, 2.2),
  );
}

void _dipBarNear(Canvas canvas, PropContext p) =>
    _bar(canvas, p, -39, 39, _dipBar, grips: [_dipGrip.x]);

const _highBar = Offset(-10, 113.5);

/// Hanging on straight arms with the legs raised [legs] degrees. The hips drift
/// back to keep the weight under the hands.
Pose _hangingRaise(double legs) {
  final lift = legs / 90;
  final lean = 5 + 8 * lift;
  final shoulder = _highBar + _dir(-92 - 5 * lift) * 30.8;
  return Pose(
    hip: shoulder - _dir(90 - lean) * _hipToArm,
    lean: lean,
    nod: 8 * lift - lean,
    hand: Reach(_highBar.dx, _highBar.dy),
    foot: Bend(legs, 4),
    footFar: Bend(legs - 3, 5),
    toe: 42 - legs,
  );
}

final _legRaise = MotionClip(
  id: 'leg_raise',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-38, -5, 42, 126),
  muscles: const {Muscle.abs},
  behind: [_highBarArm],
  front: [_highBarEnd],
  keys: _flow([
    Key(0, _hangingRaise(3), effort: .2, cue: 'Lift with your abs'),
    Key(.05, _hangingRaise(3), effort: .4),
    Key(.2, _hangingRaise(46), effort: .9),
    Key(.36, _hangingRaise(90), effort: 1, cue: 'Lower without swinging'),
    Key(.44, _hangingRaise(90), effort: 1),
    Key(.66, _hangingRaise(48), effort: .8),
    Key(.92, _hangingRaise(3), effort: .2),
  ]),
);

void _highBarArm(Canvas canvas, PropContext p) {
  const x = -33.0;
  final top = _highBar.dy;
  _post(canvas, p, x, top);
  canvas.drawLine(
    Offset(x, top),
    _highBar,
    Props.stroke(p.style.steelDark, 2.6),
  );
  canvas.drawLine(
    Offset(x, top - 13),
    Offset(x + 12, top),
    Props.stroke(p.style.steelDark, 1.8),
  );
}

void _highBarEnd(Canvas canvas, PropContext p) {
  canvas.drawCircle(_highBar, 2.4, Props.fill(p.style.steelDark));
  canvas.drawCircle(_highBar, 1.6, Props.fill(p.style.steel));
}

// ---------------------------------------------------------------------------
// On the mat
// ---------------------------------------------------------------------------

/// Thickness of the folding mat.
const _mat = 4.0;

void _foldingMat(Canvas canvas, PropContext p) {
  const left = -44.0, right = 44.0, panel = (right - left) / 4;
  final side = Color.lerp(p.style.band, const Color(0xFF000000), .22)!;
  canvas.drawRRect(Props.box(left, 0, right, _mat, 1.2), Props.fill(side));
  canvas.drawRRect(
    Props.box(left, _mat - 1.3, right, _mat, .65),
    Props.fill(p.style.band),
  );
  final fold = Props.stroke(const Color(0x40000000), .5);
  for (var x = left + panel; x < right; x += panel) {
    canvas.drawLine(Offset(x, .4), Offset(x, _mat - .4), fold);
  }
}

/// A sit-up on the way: the upper back peels off the mat first, then the hips
/// fold. The fingertips stay at the temples.
Pose _sitting(double lean, double curl, {double nod = 4, double roll = 0}) {
  final pose = Pose(
    hip: Offset(5 + roll, _mat + 5.6),
    lean: lean,
    curl: curl,
    nod: nod,
    hand: const Bend(0),
    foot: const Reach(28, _mat + Bones.ankle),
    footFar: const Reach(31, _mat + Bones.ankle),
  );
  final body = Skeleton.solve(pose, FigureView.side);
  final back = Offset(-math.cos(body.headAngle), math.sin(body.headAngle));
  final temple = body.head + back * 1.5;
  return pose.copyWith(
    hand: Reach(temple.dx, temple.dy),
    handFar: Reach(temple.dx + 1, temple.dy + 1),
  );
}

final _sitUp = MotionClip(
  id: 'sit_up',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-46, -6, 46, 68),
  muscles: const {Muscle.abs},
  behind: [_foldingMat],
  keys: _flow([
    Key(0, _sitting(-90, 5, nod: 0), effort: .25, cue: 'Curl up'),
    Key(.13, _sitting(-84, 34), effort: .95),
    Key(.27, _sitting(-48, 36), effort: 1),
    Key(.42, _sitting(-8, 20, roll: 1), effort: .5, cue: 'Roll down slowly'),
    Key(.48, _sitting(-8, 20, roll: 1), effort: .5),
    Key(.68, _sitting(-48, 36), effort: .9),
    Key(.84, _sitting(-84, 30), effort: .9),
    Key(.96, _sitting(-90, 5, nod: 0), effort: .25),
  ]),
);

/// A hip bridge: the body turns around the shoulders, which stay on the mat,
/// until it is raised [tilt] degrees.
Pose _bridge(double tilt) {
  const shoulder = Offset(-19, _mat + 6.1);
  return Pose(
    hip: shoulder + _dir(tilt) * _hipToArm,
    lean: -90 - tilt,
    nod: tilt * 1.3,
    hand: const Reach(11.6, _mat + 2.3),
    handFar: const Reach(11.4, _mat + 3.4),
    foot: const Reach(25, _mat + Bones.ankle),
    footFar: const Reach(28, _mat + Bones.ankle),
  );
}

final _gluteBridge = MotionClip(
  id: 'glute_bridge',
  seconds: 3,
  stage: const Rect.fromLTRB(-46, -6, 46, 54),
  muscles: const {Muscle.glutes, Muscle.hamstrings},
  behind: [_foldingMat],
  keys: _flow([
    Key(0, _bridge(-1), effort: .2, cue: 'Drive through your heels'),
    Key(.05, _bridge(-1), effort: .35),
    Key(.18, _bridge(13), effort: .8),
    Key(.32, _bridge(24), effort: 1, cue: 'Squeeze at the top'),
    Key(.54, _bridge(24), effort: 1, cue: 'Lower slowly'),
    Key(.74, _bridge(11), effort: .6),
    Key(.94, _bridge(-1), effort: .2),
  ]),
);

// ---------------------------------------------------------------------------
// Jumps
// ---------------------------------------------------------------------------

const _feetTogether = Reach(5, Bones.ankle);
const _feetApart = Reach(19.5, Bones.ankle);

final _jumpingJack = MotionClip(
  id: 'jumping_jack',
  seconds: 1,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-44, -5, 44, 117),
  muscles: const {Muscle.calves, Muscle.shoulders},
  keys: _flow(const [
    Key(
      0,
      Pose(hip: Offset(0, 50.6), hand: Bend(8, 14), foot: _feetTogether),
      effort: .4,
      cue: 'Land softly',
    ),
    Key(
      .12,
      Pose(hip: Offset(0, 50.8), hand: Bend(26, 14), foot: _feetTogether),
      effort: .9,
    ),
    Key(
      .27,
      Pose(
        hip: Offset(0, 54),
        shrug: .6,
        hand: Bend(96, 14),
        foot: Reach(12, 8),
      ),
      effort: .8,
    ),
    Key(
      .42,
      Pose(
        hip: Offset(0, 47.8),
        shrug: 1.4,
        hand: Bend(158, 36),
        foot: _feetApart,
      ),
      effort: .6,
    ),
    Key(
      .5,
      Pose(
        hip: Offset(0, 46.8),
        shrug: 1.6,
        hand: Bend(165, 42),
        foot: _feetApart,
      ),
      effort: .6,
    ),
    Key(
      .6,
      Pose(
        hip: Offset(0, 47.8),
        shrug: 1.4,
        hand: Bend(154, 34),
        foot: _feetApart,
      ),
      effort: 1,
    ),
    Key(
      .76,
      Pose(
        hip: Offset(0, 53.6),
        shrug: .6,
        hand: Bend(88, 12),
        foot: Reach(11.5, 7.6),
      ),
      effort: .7,
    ),
    Key(
      .92,
      Pose(hip: Offset(0, 50.8), hand: Bend(14, 12), foot: _feetTogether),
      effort: .4,
    ),
  ]),
);

/// The moment in the loop when the jumper is highest and the rope passes
/// under the feet.
const _ropeUnder = .71;

final _jumpRope = MotionClip(
  id: 'jump_rope',
  seconds: .52,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-44, -5, 44, 117),
  muscles: const {Muscle.calves, Muscle.forearms},
  behind: [(canvas, p) => _rope(canvas, p, near: false)],
  front: [(canvas, p) => _rope(canvas, p, near: true), _ropeHandles],
  keys: _flow(const [
    Key(
      0,
      Pose(
        hip: Offset(0, 50.8),
        hand: Bend(8, 42),
        foot: Reach(4.6, Bones.ankle),
      ),
      effort: .6,
      cue: 'Small hops, quick wrists',
    ),
    Key(
      .2,
      Pose(
        hip: Offset(0, 50.55),
        hand: Bend(10, 36),
        foot: Reach(4.6, Bones.ankle),
      ),
      effort: 1,
    ),
    Key(
      .42,
      Pose(
        hip: Offset(0, 51),
        hand: Bend(9, 44),
        foot: Reach(4.6, Bones.ankle + .2),
      ),
      effort: 1,
    ),
    Key(
      _ropeUnder,
      Pose(hip: Offset(0, 55.4), hand: Bend(6, 50), foot: Reach(4.9, 8.8)),
      effort: .5,
    ),
  ]),
);

/// The rope, circling the line between the hands: over the head, down in front,
/// under the feet and up behind. Two fainter copies trail after it.
///
/// Draws only what is in front of the jumper if [near], or else behind.
void _rope(Canvas canvas, PropContext p, {required bool near}) {
  final left = p.body.handFar, right = p.body.hand;
  final color = switch (p.style.plate) {
    Plate.white || Plate.steel => p.style.steel, // no colour of their own
    _ => p.style.band,
  };
  for (final (lag, alpha) in const [(.07, .22), (.035, .45), (0.0, 1.0)]) {
    final turn = (p.phase - _ropeUnder - lag) * 2 * math.pi;
    final depth = -math.sin(turn); // 1 towards us, -1 away
    if ((depth >= 0) != near) continue;
    // A curve through the hands that peaks or dips at this height.
    final middle = 53.6 - 53 * math.cos(turn);
    final pull = (middle * 4 - (left.dy + right.dy) / 2) / 3;
    final wide = 46 + 6 * depth;
    canvas.drawPath(
      Path()
        ..moveTo(left.dx, left.dy)
        ..cubicTo(-wide, pull, wide, pull, right.dx, right.dy),
      Props.stroke(color.withValues(alpha: alpha), 1.5 + .45 * depth),
    );
  }
}

void _ropeHandles(Canvas canvas, PropContext p) {
  final grip = Props.stroke(p.style.steel, 1.7);
  for (final hand in [p.body.handFar, p.body.hand]) {
    final out = Offset(hand.dx.sign * 2.6, .6);
    canvas.drawLine(hand - out, hand + out, grip);
  }
}

const _boxTop = 20.0;

// Where the feet stand before the jump and after it.
const _start = Reach(-20, Bones.ankle);
const _startFar = Reach(-16.5, Bones.ankle);
const _landed = Reach(13, _boxTop + Bones.ankle);
const _landedFar = Reach(16.5, _boxTop + Bones.ankle);

const _beforeBox = Pose(
  hip: Offset(-20.5, 50.4),
  lean: 1,
  hand: Bend(2, 12),
  handFar: Bend(10, 14),
  foot: _start,
  footFar: _startFar,
);

const _onBox = Pose(
  hip: Offset(12.3, _boxTop + 50.5),
  hand: Bend(0, 12),
  handFar: Bend(8, 14),
  foot: _landed,
  footFar: _landedFar,
);

final _boxJump = MotionClip(
  id: 'box_jump',
  seconds: 3.4,
  stage: const Rect.fromLTRB(-43, -5, 48, 126),
  muscles: const {Muscle.quads, Muscle.glutes, Muscle.calves},
  behind: [_plyoBox],
  keys: _flow([
    const Key(0, _beforeBox, effort: .2, cue: 'Swing and explode'),
    const Key(
      .14,
      Pose(
        hip: Offset(-29, 36.5),
        lean: 40,
        nod: -24,
        hand: Bend(-58, 12),
        handFar: Bend(-50, 14),
        foot: _start,
        footFar: _startFar,
      ),
      effort: .9,
    ),
    Key(
      .225,
      Pose(
        hip: const Offset(-7.5, 55.2),
        lean: 14,
        nod: -8,
        hand: const Bend(104, 24),
        handFar: const Bend(112, 24),
        foot: _tiptoe(_start, 52),
        footFar: _tiptoe(_startFar, 52),
        toe: 52,
      ),
      effort: 1,
    ),
    const Key(
      .29,
      Pose(
        hip: Offset(2.5, 67),
        lean: 22,
        nod: -12,
        hand: Bend(84, 44),
        handFar: Bend(92, 44),
        foot: Reach(6, 33),
        footFar: Reach(9.5, 34),
        toe: 8,
      ),
      effort: .5,
      cue: 'Land soft and quiet',
    ),
    const Key(
      .35,
      Pose(
        hip: Offset(8, 62.5),
        lean: 24,
        nod: -12,
        hand: Bend(58, 66),
        handFar: Bend(66, 66),
        foot: _landed,
        footFar: _landedFar,
      ),
      effort: .7,
    ),
    const Key(
      .4,
      Pose(
        hip: Offset(4.6, 57.5),
        lean: 32,
        nod: -16,
        hand: Bend(44, 74),
        handFar: Bend(52, 74),
        foot: _landed,
        footFar: _landedFar,
      ),
      effort: .95,
    ),
    const Key(.51, _onBox, effort: .4, cue: 'Step back down'),
    const Key(.58, _onBox, effort: .2),
    // One foot goes back to the floor while the other leg lowers the body.
    const Key(
      .66,
      Pose(
        hip: Offset(8.5, 66),
        lean: 12,
        nod: 8,
        hand: Bend(8, 20),
        handFar: Bend(18, 22),
        foot: Reach(-1, 28),
        footFar: _landedFar,
        toe: 22,
        toeFar: 0,
      ),
      effort: .5,
    ),
    const Key(
      .71,
      Pose(
        hip: Offset(2.5, 58.5),
        lean: 16,
        nod: 10,
        hand: Bend(14, 24),
        handFar: Bend(24, 26),
        foot: Reach(-12, 19),
        footFar: _landedFar,
        toe: 30,
        toeFar: 0,
      ),
      effort: .6,
    ),
    Key(
      .77,
      Pose(
        hip: const Offset(-5, 50.5),
        lean: 17,
        nod: 8,
        hand: const Bend(14, 24),
        handFar: const Bend(24, 26),
        foot: _tiptoe(_start, 30),
        footFar: _landedFar,
        toe: 30,
        toeFar: 0,
      ),
      effort: .6,
    ),
    const Key(
      .83,
      Pose(
        hip: Offset(-14, 49.6),
        lean: 10,
        nod: 2,
        hand: Bend(6, 18),
        handFar: Bend(14, 20),
        foot: _start,
        footFar: Reach(3, 28),
        toe: 0,
        toeFar: 18,
      ),
      effort: .4,
    ),
    const Key(
      .88,
      Pose(
        hip: Offset(-18.5, 50),
        lean: 5,
        hand: Bend(3, 14),
        handFar: Bend(10, 16),
        foot: _start,
        footFar: Reach(-10, 17),
        toe: 0,
        toeFar: 22,
      ),
      effort: .3,
    ),
    const Key(.94, _beforeBox, effort: .2),
  ]),
);

void _plyoBox(Canvas canvas, PropContext p) {
  const left = 3.0, right = 40.0;
  Props.block(left: left, right: right, top: _boxTop)(canvas, p);
  canvas.drawRRect(
    Props.box(left, _boxTop - 2, right, _boxTop, 1),
    Props.fill(p.style.band),
  );
  canvas.drawRRect(
    Props.box(16, 7.8, 27, 11, 1.6),
    Props.fill(const Color(0x52000000)),
  );
}

// Where the feet stand before and after a burpee.
const _feetIn = Reach(0, Bones.ankle);
const _feetInFar = Reach(3.5, Bones.ankle);

const _burpeeStand = Pose(
  hip: Offset(0, 50.4),
  lean: 1,
  hand: Reach(3.5, 45.8),
  handFar: Reach(8, 46.4),
  foot: _feetIn,
  footFar: _feetInFar,
);

/// Folded up small with the hands planted, heels lifted by [heel] degrees.
Pose _squatThrust(double heel) => Pose(
  hip: const Offset(-7.5, 19.8),
  lean: 64,
  nod: -24,
  hand: _palm,
  handFar: _palmFar,
  foot: _tiptoe(_feetIn, heel),
  footFar: _tiptoe(_feetInFar, heel),
  toe: heel,
);

/// Hands planted, hips high, both feet on their way to or from the plank.
const _feetFlying = Pose(
  hip: Offset(-5, 36),
  lean: 97,
  nod: -34,
  hand: _palm,
  handFar: _palmFar,
  foot: Reach(-24, 17),
  footFar: Reach(-20, 18),
  toe: 64,
);

/// The same board as in a push-up, with the feet given as points so they can
/// jump in and out of it.
Pose _burpeePlank(double tilt) => _board(tilt).copyWith(
  foot: Reach(_tipped.dx, _tipped.dy),
  footFar: Reach(_tipped.dx, _tipped.dy + 1),
);

final _burpee = MotionClip(
  id: 'burpee',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-54, -5, 48, 121),
  muscles: const {Muscle.quads, Muscle.chest, Muscle.shoulders},
  keys: _flow([
    const Key(0, _burpeeStand, effort: .2, cue: 'Hands down, jump back'),
    Key(
      .05,
      Pose(
        hip: const Offset(-7.5, 35),
        lean: 42,
        nod: -14,
        hand: const Reach(14, 26),
        handFar: const Reach(18, 27),
        foot: _tiptoe(_feetIn, 8),
        footFar: _tiptoe(_feetInFar, 8),
        toe: 8,
      ),
      effort: .5,
    ),
    Key(.1, _squatThrust(32), effort: .7),
    const Key(.15, _feetFlying, effort: .6),
    Key(.2, _burpeePlank(15.5), effort: .6),
    Key(.27, _burpeePlank(8), effort: .8),
    Key(.34, _burpeePlank(.3), effort: .9),
    Key(.37, _burpeePlank(.3), effort: .95),
    Key(.42, _burpeePlank(9), effort: .95),
    Key(.47, _burpeePlank(18.5), effort: .8, cue: 'Feet in, then jump'),
    Key(.5, _burpeePlank(18.5), effort: .6),
    const Key(.555, _feetFlying, effort: .7),
    Key(.61, _squatThrust(20), effort: .9),
    Key(
      .7,
      Pose(
        hip: const Offset(3.5, 55),
        lean: 5,
        nod: -6,
        hand: const Reach(29, 95),
        handFar: const Reach(31, 93),
        foot: _tiptoe(_feetIn, 50),
        footFar: _tiptoe(_feetInFar, 50),
        toe: 50,
      ),
      effort: 1,
    ),
    const Key(
      .76,
      Pose(
        hip: Offset(3.5, 60),
        lean: -2,
        nod: -4,
        hand: Reach(7, 114.4),
        handFar: Reach(11, 113.6),
        foot: Reach(.5, 14.2),
        footFar: Reach(5, 15),
        toe: 52,
      ),
      effort: .8,
      cue: 'Land softly',
    ),
    Key(
      .82,
      Pose(
        hip: const Offset(2, 52.5),
        lean: 5,
        hand: const Reach(29, 84),
        handFar: const Reach(31, 82),
        foot: _tiptoe(_feetIn, 16),
        footFar: _tiptoe(_feetInFar, 16),
        toe: 16,
      ),
      effort: .5,
    ),
    const Key(
      .88,
      Pose(
        hip: Offset(-6.5, 40),
        lean: 25,
        nod: -12,
        hand: Reach(16, 42),
        handFar: Reach(20, 43),
        foot: _feetIn,
        footFar: _feetInFar,
      ),
      effort: .6,
    ),
    const Key(.98, _burpeeStand, effort: .2),
  ]),
);

// ---------------------------------------------------------------------------
// Strides
// ---------------------------------------------------------------------------

/// How far the floor passes under the athlete with each lunge.
const _lungeStep = 57.0;

/// A planted foot at moment [t] of a lunge. It travels back with the floor.
Reach _lungeFoot(double t, double heel) =>
    _tiptoe(Reach(21.5 - _lungeStep * t, Bones.ankle), heel);

final _walkingLunge = MotionClip(
  id: 'walking_lunge',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-43, -5, 49, 104),
  stride: true,
  muscles: const {Muscle.quads, Muscle.glutes},
  behind: [_passingLane],
  keys: _flow(stride: true, [
    Key(
      0,
      Pose(
        hip: const Offset(-2, 28.5),
        lean: 5,
        nod: -3,
        hand: const Bend(-34, 74),
        handFar: const Bend(30, 78),
        foot: _lungeFoot(0, 0),
        footFar: _lungeFoot(1, 70),
        toe: 0,
        toeFar: 70,
      ),
      effort: 1,
      cue: 'Drive through the front heel',
    ),
    Key(
      .12,
      Pose(
        hip: const Offset(-5.3, 33.5),
        lean: 8,
        nod: -5,
        hand: const Bend(-28, 72),
        handFar: const Bend(24, 76),
        foot: _lungeFoot(.12, 0),
        footFar: const Reach(-31, 13),
        toe: 0,
        toeFar: 80,
      ),
      effort: 1,
    ),
    Key(
      .28,
      Pose(
        hip: const Offset(-5, 44.5),
        lean: 7,
        nod: -4,
        hand: const Bend(-12, 66),
        handFar: const Bend(8, 68),
        foot: _lungeFoot(.28, 0),
        footFar: const Reach(-19, 19),
        toe: 0,
        toeFar: 66,
      ),
      effort: .8,
    ),
    Key(
      .45,
      Pose(
        hip: const Offset(-4.6, 50.2),
        lean: 3,
        hand: const Bend(8, 66),
        handFar: const Bend(-10, 64),
        foot: _lungeFoot(.45, 0),
        footFar: const Reach(9.4, 17.1),
        toe: 0,
        toeFar: 14,
      ),
      effort: .4,
      cue: 'Long step, chest tall',
    ),
    Key(
      .62,
      Pose(
        hip: const Offset(-.8, 47.8),
        lean: 4,
        hand: const Bend(22, 72),
        handFar: const Bend(-24, 70),
        foot: _lungeFoot(.62, 12),
        footFar: const Reach(25.5, 13.5),
        toe: 12,
        toeFar: -8,
      ),
      effort: .3,
    ),
    // The foot is already on its way back with the floor when it lands.
    Key(
      .74,
      Pose(
        hip: const Offset(2.8, 41.2),
        lean: 6,
        nod: -3,
        hand: const Bend(29, 77),
        handFar: const Bend(-32, 73),
        foot: _lungeFoot(.74, 32),
        footFar: const Reach(34.2, 6.9),
        toe: 32,
        toeFar: -13,
      ),
      effort: .5,
    ),
    Key(
      .79,
      Pose(
        hip: const Offset(3.2, 37.6),
        lean: 6,
        nod: -3,
        hand: const Bend(30, 78),
        handFar: const Bend(-33, 74),
        foot: _lungeFoot(.79, 42),
        footFar: _lungeFoot(-.21, -13),
        toe: 42,
        toeFar: -13,
      ),
      effort: .65,
    ),
    Key(
      .85,
      Pose(
        hip: const Offset(2.3, 34),
        lean: 6,
        nod: -3,
        hand: const Bend(31, 78),
        handFar: const Bend(-34, 74),
        foot: _lungeFoot(.85, 52),
        footFar: _lungeFoot(-.15, 0),
        toe: 52,
        toeFar: 0,
      ),
      effort: .8,
    ),
  ]),
);

/// Lane marks that pass with the floor, so the camera seems to follow the
/// athlete. They fade out towards the edges of the picture.
void _passingLane(Canvas canvas, PropContext p) {
  const left = -43.0, right = 49.0, length = 7.0, gap = _lungeStep / 2;
  final shift = p.phase * 2 * _lungeStep % gap;
  for (var x = left + gap - shift; x < right - length; x += gap) {
    final edge = math.min(x - left, right - length - x) / 14;
    canvas.drawRRect(
      Props.box(x, -2.9, x + length, -1.9, .5),
      Props.fill(
        p.style.steelDark.withValues(alpha: .7 * clampDouble(edge, 0, 1)),
      ),
    );
  }
}

/// A way of walking or running, told in the joint angles of one leg and one arm
/// through a whole stride. The other side does the same half a stride later.
class _Gait {
  _Gait({
    required this.stride,
    required this.contact,
    required this.reach,
    required this.leg,
    required this.arm,
    required this.body,
    this.floor = 0,
  });

  /// How far the ground passes in one stride.
  final double stride;

  /// The share of a stride that a foot is down. It lands [reach] ahead of the
  /// hips and then travels back with the ground, whatever [leg] says.
  final double contact;
  final double reach;

  /// Thigh, knee and foot pitch, in the degrees of [Bend] and [Pose.toe].
  final _Loop leg;

  /// Upper arm and elbow, in the degrees of [Bend].
  final _Loop arm;

  /// Hip height, lean and effort over one step.
  final _Loop body;
  final double floor;

  // What the joint angles miss the ground by when the foot leaves and when it
  // lands. Spread over the swing it is too little to see.
  late final Offset _leaving = _planted(contact) - _swung(contact);
  late final Offset _landing = _planted(0) - _swung(0);

  Offset _hip(double t) => Offset(0, floor + body(t * 2)[0]);

  Offset _planted(double t) =>
      Offset(reach - stride * t, floor) + _overFoot(leg(t)[2]);

  Offset _swung(double t) {
    final [thigh, knee, _] = leg(t);
    return _hip(t) +
        _dir(thigh - 90) * Bones.thigh +
        _dir(thigh - knee - 90) * Bones.shin;
  }

  Reach _ankle(double t) {
    final air = (t - contact) / (1 - contact);
    final at = air <= 0
        ? _planted(t)
        : _swung(t) + Offset.lerp(_leaving, _landing, air)!;
    return Reach(at.dx, at.dy);
  }

  Bend _swingArm(double t) {
    final [upper, elbow] = arm(t);
    return Bend(upper, elbow);
  }

  /// The keys of one step, for a clip with [MotionClip.stride].
  List<Key> keys({required String cue}) {
    const count = 24;
    return [
      for (var i = 0; i < count; i++) _key(i / count, i == 0 ? cue : null),
    ];
  }

  Key _key(double step, String? cue) {
    final near = step / 2, far = near + .5;
    final [_, lean, effort] = body(step);
    return Key(
      step,
      Pose(
        hip: _hip(near),
        lean: lean,
        nod: -lean * .8,
        hand: _swingArm(near),
        handFar: _swingArm(far),
        foot: _ankle(near),
        footFar: _ankle(far),
        toe: leg(near)[2],
        toeFar: leg(far)[2],
      ),
      ease: Curves.linear,
      effort: effort,
      cue: cue,
    );
  }
}

/// How far the ground passes in one loop of the `run` and `walk` clips, in rig
/// units. Move the figure on by this much per loop and its feet don't slide.
const runStride = 116.0;
const walkStride = 82.0;

/// Height of the treadmill's belt.
const _belt = 6.0;

final _running = _Gait(
  stride: runStride,
  contact: .36,
  reach: 12,
  floor: _belt,
  leg: const _Loop([
    (0, [23.5, 18, -6]), // contact, on a soft knee
    (.05, [24.3, 32, 0]),
    (.12, [18.5, 43, 0]), // down: the knee takes the landing
    (.19, [8, 43, 3]),
    (.25, [-2, 38, 16]), // passing, the heel comes up
    (.31, [-11, 31, 40]),
    (.36, [-20.5, 20, 58]), // toe-off
    (.42, [-22.5, 34, 77]), // up: both feet in the air
    (.48, [-16, 58, 92]),
    (.55, [-2, 83, 99]), // the heel folds up behind
    (.63, [15, 98, 92]),
    (.71, [30, 92, 66]),
    (.79, [39, 70, 30]), // the knee drives through
    (.85, [39.5, 48, 8]),
    (.91, [35, 28, -7]), // reaching
    (.96, [28.5, 18, -10]), // already pulling back
  ]),
  arm: const _Loop([
    (0, [-54, 78]),
    (.25, [-20, 80]),
    (.5, [20, 108]),
    (.75, [-16, 90]),
  ]),
  body: const _Loop([
    (0, [49.15, 7, .5]),
    (.1, [48.75, 7.3, .6]),
    (.24, [47.7, 7.7, .7]),
    (.38, [47, 8, .85]),
    (.5, [47.8, 7.8, .95]),
    (.6, [49.1, 7.4, 1]),
    (.72, [50.15, 7, 1]),
    (.86, [50.6, 6.6, .6]),
    (.95, [49.75, 6.8, .5]),
  ]),
);

final _run = MotionClip(
  id: 'run',
  seconds: .72,
  stage: const Rect.fromLTRB(-50, -5, 48, 110),
  stride: true,
  muscles: const {Muscle.quads, Muscle.calves, Muscle.glutes},
  behind: [_treadmill],
  keys: _running.keys(cue: 'Quick, light steps'),
);

void _treadmill(Canvas canvas, PropContext p) {
  final style = p.style;
  // Mast, handle and a console that faces the runner.
  canvas.drawLine(
    const Offset(41, 6),
    const Offset(36, 61),
    Props.stroke(style.steelDark, 2.8),
  );
  canvas.drawLine(
    const Offset(37, 51),
    const Offset(25, 51),
    Props.stroke(style.steelDark, 2.2),
  );
  canvas.save();
  canvas.translate(35, 64);
  canvas.rotate(.5);
  canvas.drawRRect(Props.box(-3, -6, 3, 6, 1.6), Props.fill(style.steelDark));
  canvas.drawRRect(Props.box(-3.4, -4, -1.6, 4, .8), Props.fill(style.band));
  canvas.restore();

  // Deck, motor and the belt with its passing marks.
  final body = Props.fill(style.pad);
  canvas.drawRRect(Props.box(-46, 1, 44, _belt - 1.2, 1.8), body);
  canvas.drawRRect(Props.box(33, 1, 46, _belt + 3, 3), body);
  final belt = Props.box(-46, _belt - 1.8, 34, _belt, .9);
  canvas.drawRRect(belt, Props.fill(style.steelDark));
  canvas.save();
  canvas.clipRRect(belt);
  const gap = runStride / 5;
  final mark = Props.fill(style.steel);
  for (var x = -46 - p.phase * runStride % gap; x < 34; x += gap) {
    canvas.drawRect(Rect.fromLTRB(x, _belt - 1.8, x + 8, _belt), mark);
  }
  canvas.restore();
}

final _walking = _Gait(
  stride: walkStride,
  contact: .6,
  reach: 17.2,
  leg: const _Loop([
    (0, [23.5, 9, -18]), // contact, on the heel
    (.07, [25, 19, 0]), // down: both feet share the weight
    (.14, [20.5, 25, 0]),
    (.25, [6.5, 20, 0]), // passing
    (.34, [-6, 13, 3]), // up, over a straight leg
    (.43, [-15, 12, 11]),
    (.5, [-20.5, 13, 23]),
    (.56, [-22.5, 18, 40]),
    (.6, [-20, 26, 57]), // toe-off
    (.66, [-4, 51, 66]),
    (.72, [10, 64, 57]),
    (.79, [21, 60, 30]), // the foot swings through just over the floor
    (.86, [27, 41, 5]),
    (.92, [27.5, 21, -10]),
    (.965, [25.5, 10.5, -17]), // reaching
  ]),
  arm: const _Loop([
    (0, [-20, 10]),
    (.28, [2, 14]),
    (.52, [24, 30]),
    (.78, [2, 20]),
  ]),
  body: const _Loop([
    (0, [48.55, 3, .55]),
    (.08, [48.6, 3.3, .5]),
    (.18, [48.8, 3.4, .45]),
    (.3, [49.45, 3, .35]),
    (.42, [50, 2.6, .25]),
    (.55, [50.25, 2.3, .25]),
    (.7, [49.95, 2.3, .4]),
    (.84, [49.25, 2.6, .6]),
  ]),
);

final _walk = MotionClip(
  id: 'walk',
  seconds: 1.1,
  stage: const Rect.fromLTRB(-42, -5, 42, 104),
  stride: true,
  muscles: const {Muscle.calves, Muscle.glutes},
  keys: _walking.keys(cue: 'Tall and relaxed'),
);

// ---------------------------------------------------------------------------
// In-betweens
// ---------------------------------------------------------------------------

/// From the hips to where the arms attach, on a straight back.
const _hipToArm = Bones.torso - 3.4;

/// Unit vector at [degrees] above straight ahead.
Offset _dir(double degrees) => Offset.fromDirection(degrees * math.pi / 180);

/// Draws the in-betweens of a few hand-made poses, so the body flows through
/// them instead of stopping at each one. See [_Loop].
List<Key> _flow(List<Key> keys, {bool stride = false}) {
  // At most two frames apart, even in the longest clip.
  const perLoop = 120;
  // The keys of a stride are half a loop. Their mirror image is the rest.
  final share = stride ? .5 : 1.0;
  final loop = _Loop([
    for (final k in keys) (k.at * share, _numbers(k.pose, k.effort)),
    if (stride)
      for (final k in keys)
        (k.at * share + .5, _numbers(k.pose.swapped, k.effort)),
  ]);
  final flowing = <Key>[];
  for (final (i, key) in keys.indexed) {
    final span = (i + 1 < keys.length ? keys[i + 1].at : 1) - key.at;
    final count = (span * share * perLoop).ceil();
    for (var n = 0; n < count; n++) {
      final at = key.at + span * n / count;
      final cue = n == 0 ? key.cue : null;
      flowing.add(_keyFrom(loop(at * share), at, like: key.pose, cue: cue));
    }
  }
  return flowing;
}

/// A pose as numbers that can be blended one by one.
List<double> _numbers(Pose p, double effort) => [
  p.hip.dx,
  p.hip.dy,
  p.lean,
  p.curl,
  p.nod,
  p.shrug,
  ..._limbNumbers(p.hand),
  ..._limbNumbers(p.handFar ?? p.hand),
  ..._footNumbers(p.foot, p.toe),
  ..._footNumbers(p.footFar ?? p.foot, p.toeFar ?? p.toe),
  effort,
];

/// The way back from [_numbers], with the kind of limbs that [like] has.
Key _keyFrom(List<double> v, double at, {required Pose like, String? cue}) {
  final Pose(:hand, :handFar, :foot, :footFar) = like;
  return Key(
    at,
    Pose(
      hip: Offset(v[0], v[1]),
      lean: v[2],
      curl: v[3],
      nod: v[4],
      shrug: v[5],
      hand: _limb(hand, v[6], v[7]),
      handFar: handFar == null ? null : _limb(handFar, v[8], v[9]),
      foot: _foot(foot, v[10], v[11], v[12]),
      toe: v[12],
      footFar: footFar == null ? null : _foot(footFar, v[13], v[14], v[15]),
      toeFar: v[15],
    ),
    ease: Curves.linear,
    effort: v[16],
    cue: cue,
  );
}

List<double> _limbNumbers(Limb limb) => switch (limb) {
  Reach(:final x, :final y) => [x, y],
  Bend(:final root, :final joint) => [root, joint],
};

Limb _limb(Limb like, double a, double b) => switch (like) {
  Reach(:final flip) => Reach(a, b, flip: flip),
  Bend() => Bend(a, b),
};

/// A foot in the terms it is planted in: the spot it stands on, its height and
/// its pitch. In-betweens of these can't slip or sink into the floor.
List<double> _footNumbers(Limb foot, double pitch) {
  final ankle = _overFoot(pitch);
  return switch (foot) {
    Reach(:final x, :final y) => [x - ankle.dx, y - ankle.dy, pitch],
    Bend(:final root, :final joint) => [root, joint, pitch],
  };
}

Limb _foot(Limb like, double a, double b, double pitch) {
  final ankle = _overFoot(pitch);
  return switch (like) {
    Reach() => Reach(a + ankle.dx, b + ankle.dy),
    Bend() => Bend(a, b),
  };
}

/// The [flat] foot with its heel lifted by [pitch] degrees, or its toes if that
/// is negative. What touches the floor stays where it is.
Reach _tiptoe(Reach flat, double pitch) {
  final ankle = _overFoot(pitch);
  return Reach(flat.x + ankle.dx, flat.y - Bones.ankle + ankle.dy);
}

/// Where the ankle is over a foot that rolls on its toe cap or its heel. Zero
/// is the spot on the floor right under the ankle of the flat foot.
Offset _overFoot(double pitch) {
  const round = 1.2; // radius of toe cap and heel
  final pivot = Offset(pitch < 0 ? -2.7 : 8.6, round - Bones.ankle);
  final turn = _dir(-pitch);
  return Offset(
    pivot.dx - pivot.dx * turn.dx + pivot.dy * turn.dy,
    round - pivot.dx * turn.dy - pivot.dy * turn.dx,
  );
}

/// A smooth closed curve through rows of numbers.
///
/// It passes each row at speed, never overshoots, turns softly where a number
/// changes direction and rests where two rows in a line are equal. So planted
/// hands and feet stay put while everything else keeps flowing.
class _Loop {
  const _Loop(this.rows);

  /// Moments from 0 to 1, in order, and the numbers at that moment.
  final List<(double, List<double>)> rows;

  List<double> call(double t) {
    final phase = t - t.floorToDouble();
    var i = rows.length - 1;
    while (i > 0 && rows[i].$1 > phase) {
      i--;
    }
    final span = _span(i);
    final u = (phase - rows[i].$1) / span;
    final a = _row(i), b = _row(i + 1);
    return [
      for (var c = 0; c < a.length; c++)
        _hermite(a[c], b[c], _speed(i, c) * span, _speed(i + 1, c) * span, u),
    ];
  }

  List<double> _row(int i) => rows[i % rows.length].$2;

  double _span(int i) {
    final row = i % rows.length, next = (row + 1) % rows.length;
    return rows[next].$1 - rows[row].$1 + (next == 0 ? 1 : 0);
  }

  double _slope(int i, int c) => (_row(i + 1)[c] - _row(i)[c]) / _span(i);

  /// Speed of number [c] through row [i]: a mean of the slopes on both sides,
  /// held back so the curve stays between the rows.
  double _speed(int i, int c) {
    final into = _slope(i - 1, c), out = _slope(i, c);
    if (into * out <= 0) return 0;
    final before = _span(i - 1), after = _span(i);
    final mean = (into * after + out * before) / (before + after);
    final limit = 3.0 * math.min(into.abs(), out.abs());
    return clampDouble(mean, -limit, limit);
  }

  static double _hermite(double a, double b, double va, double vb, double u) {
    final u2 = u * u, u3 = u2 * u;
    return a * (2 * u3 - 3 * u2 + 1) +
        b * (3 * u2 - 2 * u3) +
        va * (u3 - 2 * u2 + u) +
        vb * (u3 - u2);
  }
}
