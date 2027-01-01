import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart';

import '../../domain/muscle.dart';
import '../theme/plates.dart';
import 'props.dart';
import 'rig.dart';

/// Machines, studio classes, mobility work and gestures.
final List<MotionClip> studioClips = [
  _latPulldown,
  _tricepsPushdown,
  _cableRow,
  _legExtension,
  _legPress,
  _bike,
  _rower,
  _jabCross,
  _battleRopes,
  _sunFlow,
  _warrior,
  _catCow,
  _forwardFold,
  _dance,
  _wave,
  _celebrate,
  _sitRest,
];

// ---------------------------------------------------------------------------
// Equipment
// ---------------------------------------------------------------------------

/// Machine parts, drawn in the same flat style as [Props].
abstract final class _Gear {
  /// Colour of a weight that moves: the role's plate. White only turns up on
  /// light cards, where it would vanish, so it becomes steel.
  static Color weight(FigureStyle s) =>
      s.plate == Plate.white ? s.steelDark : s.plate.fill;

  /// The role's colour for things that are worn or held.
  static Color accent(FigureStyle s) =>
      s.plate == Plate.white ? s.steelDark : s.band;

  /// [accent] for the far one of a pair: a step closer to the background.
  static Color accentFar(FigureStyle s) {
    final dark = s.near.computeLuminance() > .5;
    return Color.lerp(
      accent(s),
      dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF),
      .38,
    )!;
  }

  /// Big frames sit back, so the athlete and the weight stay in front.
  static Color frame(FigureStyle s) => Color.lerp(s.steelDark, s.pad, .5)!;

  /// A frame tube.
  static void tube(
    Canvas canvas,
    FigureStyle s,
    Offset a,
    Offset b, [
    double width = 2.6,
  ]) => canvas.drawLine(a, b, Props.stroke(frame(s), width));

  /// A steel bar end or pivot, seen end on.
  static void hub(Canvas canvas, FigureStyle s, Offset at) {
    canvas.drawCircle(at, 2.3, Props.fill(s.steelDark));
    canvas.drawCircle(at, 1.4, Props.fill(s.steel));
  }

  static void cable(Canvas canvas, FigureStyle s, Offset a, Offset b) =>
      canvas.drawLine(a, b, Props.stroke(s.steel, .9));

  /// An upholstered pad. The body rests on the line from [a] to [b], with the
  /// padding on the right-hand side of that direction.
  static void pad(
    Canvas canvas,
    FigureStyle s,
    Offset a,
    Offset b, {
    double thick = 4.8,
  }) {
    final d = b - a;
    canvas.save();
    canvas.translate(a.dx, a.dy);
    canvas.rotate(d.direction);
    canvas.drawRRect(Props.box(0, -thick, d.distance, 0, 2), Props.fill(s.pad));
    canvas.drawRRect(
      Props.box(0, -1.5, d.distance, 0, .8),
      Props.fill(s.padTop),
    );
    canvas.restore();
  }

  /// A thin mat on the floor.
  static PropPainter mat({required double left, required double right}) =>
      (canvas, p) => canvas.drawRRect(
        Props.box(left, 0, right, 1.5, .7),
        Props.fill(accent(p.style).withValues(alpha: .55)),
      );

  /// A foam roller seen end on.
  static void roller(
    Canvas canvas,
    FigureStyle s,
    Offset at, [
    double r = 3.7,
  ]) {
    canvas.drawCircle(at, r, Props.fill(s.pad));
    canvas.drawCircle(at, r - .6, Props.stroke(s.padTop, 1.2));
    canvas.drawCircle(at, r * .3, Props.fill(s.steel));
  }

  /// A pulley wheel that turns as cable runs over it.
  static void pulley(Canvas canvas, FigureStyle s, Offset at, double travel) {
    const r = 3.0;
    canvas.drawCircle(at, r, Props.fill(s.steelDark));
    final spoke = Props.stroke(s.steel, .8);
    for (var i = 0; i < 3; i++) {
      final d = Offset.fromDirection(travel / r + i * math.pi * 2 / 3, r * .68);
      canvas.drawLine(at, at + d, spoke);
    }
    canvas.drawCircle(at, .9, Props.fill(s.steel));
  }

  /// A weight stack on two guide rods. The top plates ride up by [lift].
  static void stack(
    Canvas canvas,
    FigureStyle s, {
    required double x,
    required double top,
    required double lift,
  }) {
    final rod = Props.stroke(s.steelDark, .9);
    for (final dx in const [-3.2, 3.2]) {
      canvas.drawLine(Offset(x + dx, 2), Offset(x + dx, top), rod);
    }
    final resting = Props.fill(s.pad);
    final moving = Props.fill(weight(s));
    for (var i = 0; i < 9; i++) {
      final up = i >= 5;
      final y = 2.6 + i * 4.1 + (up ? lift : 0);
      canvas.drawRRect(
        Props.box(x - 5.6, y, x + 5.6, y + 3.5, .7),
        up ? moving : resting,
      );
    }
    cable(canvas, s, Offset(x, 2.6 + 9 * 4.1 + lift), Offset(x, top));
  }

  /// A tall cable tower: the stack stands at [x] and its cable runs over two
  /// pulleys to come down at [drop], ending wherever [to] is.
  static PropPainter tower({
    required double x,
    required double drop,
    required double rest,
    required Offset Function(Skeleton b) to,
  }) => (canvas, p) {
    final s = p.style;
    const top = 92.0;
    const beam = top + 5.5;
    final end = to(p.body);
    final from = Offset(drop, top);
    final run = (from - end).distance - rest;
    final lift = run.clamp(0.0, 50.0);
    final post = x + 9;
    tube(canvas, s, Offset(x - 8, 1.3), Offset(post + 1, 1.3));
    tube(canvas, s, Offset(post, 1.3), Offset(post, beam), 3.2);
    tube(canvas, s, Offset(post, beam), Offset(drop + 3, beam), 3.2);
    for (final px in [drop + 3, x - 3]) {
      tube(canvas, s, Offset(px, beam), Offset(px, top), 1.6);
    }
    stack(canvas, s, x: x, top: top, lift: lift);
    cable(canvas, s, Offset(drop + 3, top + 3), Offset(x - 3, top + 3));
    cable(canvas, s, from, end);
    pulley(canvas, s, Offset(drop + 3, top), run);
    pulley(canvas, s, Offset(x - 3, top), run);
  };
}

// ---------------------------------------------------------------------------
// Timing and geometry
// ---------------------------------------------------------------------------

/// Keys at even steps, for movements that follow a formula: a turning crank, or
/// a flow in which hips, chest and head each keep their own time.
List<Key> _steps(
  int count,
  Pose Function(double t) pose, {
  double Function(double t)? effort,
  List<(double at, String cue)> cues = const [],
}) {
  final cueAt = {for (final (at, cue) in cues) (at * count).round(): cue};
  return [
    for (var i = 0; i < count; i++)
      Key(
        i / count,
        pose(i / count),
        ease: Curves.linear,
        effort: effort?.call(i / count) ?? 0,
        cue: cueAt[i],
      ),
  ];
}

double _mix(double a, double b, double t) => a + (b - a) * t;

/// Eases from 0 to 1 while [t] goes from [a] to [b].
double _ramp(double t, double a, double b) =>
    Curves.easeInOutSine.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// Rises from 0 to 1 between [a] and [b], and falls back between [c] and [d].
double _swell(double t, double a, double b, double c, double d) =>
    _ramp(t, a, b) - _ramp(t, c, d);

/// The ankle of a foot that pivots on [point], with the heel lifted by [pitch]
/// degrees. Seen from a flat foot, that point is [ahead] of the ankle and
/// [below] it.
Offset _ankleOver(
  Offset point,
  double pitch, {
  double ahead = 8,
  double below = Bones.ankle,
}) {
  final a = pitch * math.pi / 180;
  return point -
      Offset(
        ahead * math.cos(a) - below * math.sin(a),
        -ahead * math.sin(a) - below * math.cos(a),
      );
}

Offset _hand(Skeleton b) => b.hand;

/// The point [by] units from the near hand towards [to].
Offset _ahead(Skeleton b, Offset to, double by) {
  final d = to - b.hand;
  return b.hand + d / math.max(.01, d.distance) * by;
}

/// Puts equipment between the legs: over the far one, behind the near one.
///
/// The near side is already on the canvas when props in `middle` paint, so its
/// outline is cut out of them. The holes have the shapes `FigurePainter` gives
/// the near leg, each lying along its bone from x = 0.
abstract final class _BetweenLegs {
  static final _pelvis = _bone(Bones.torso / 2, 5.7, 5.2);
  static final _thigh = _bone(Bones.thigh, 5.4, 3.9);
  static final _shin = _bone(Bones.shin, 3.8, 2.4);
  static final _foot = _sheet(
    Path()
      ..moveTo(-3.6, -1)
      ..quadraticBezierTo(-4.2, -4, -2.6, -4)
      ..lineTo(8.6, -4)
      ..quadraticBezierTo(10.6, -3.8, 9.4, -2)
      ..quadraticBezierTo(6.5, .2, 2.2, 1)
      ..close(),
  );

  static Path _bone(double length, double ra, double rb) => _sheet(
    Path()
      ..moveTo(0, -ra)
      ..lineTo(length, -rb)
      ..arcToPoint(Offset(length, rb), radius: Radius.circular(rb))
      ..lineTo(0, ra)
      ..arcToPoint(Offset(0, -ra), radius: Radius.circular(ra))
      ..close(),
  );

  static Path _sheet(Path hole) => hole
    ..fillType = PathFillType.evenOdd
    ..addRect(const Rect.fromLTRB(-400, -400, 400, 400));

  static void _cut(Canvas canvas, Path sheet, Offset at, double turn) {
    canvas.translate(at.dx, at.dy);
    canvas.rotate(turn);
    canvas.clipPath(sheet);
    canvas.rotate(-turn);
    canvas.translate(-at.dx, -at.dy);
  }

  static PropPainter place(PropPainter prop) => (canvas, p) {
    final b = p.body;
    canvas.save();
    _cut(canvas, _pelvis, b.hip, (b.spine - b.hip).direction);
    _cut(canvas, _thigh, b.hipNear, (b.knee - b.hipNear).direction);
    _cut(canvas, _shin, b.knee, (b.ankle - b.knee).direction);
    _cut(canvas, _foot, b.ankle, -b.toe * math.pi / 180);
    prop(canvas, p);
    canvas.restore();
  };
}

// ---------------------------------------------------------------------------
// Machines
// ---------------------------------------------------------------------------

Offset _barHook(Skeleton b) => b.hand + const Offset(0, 5);

/// Seated under the bar with the thighs held down.
Pose _pulldownPose({
  required double lean,
  required Offset bar,
  double shrug = 0,
}) => Pose(
  hip: const Offset(-6, 30),
  lean: lean,
  nod: 5,
  shrug: shrug,
  hand: Reach(bar.dx, bar.dy),
  foot: const Reach(17.6, Bones.ankle),
  footFar: const Reach(20.4, Bones.ankle),
);

final _latPulldown = MotionClip(
  id: 'lat_pulldown',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-30, -5, 50, 108),
  muscles: {Muscle.lats, Muscle.biceps},
  behind: [
    (canvas, p) {
      final s = p.style;
      _Gear.tube(canvas, s, const Offset(-16, 1.3), const Offset(40, 1.3));
      _Gear.tube(canvas, s, const Offset(-4, 1.3), const Offset(-4, 21));
      _Gear.tube(
        canvas,
        s,
        const Offset(47, 35.4),
        const Offset(11.5, 35.4),
        2,
      );
      _Gear.pad(canvas, s, const Offset(-16, 24.4), const Offset(6, 24.4));
    },
    _Gear.tower(x: 38, drop: 4.4, rest: 3, to: _barHook),
    (canvas, p) => canvas.drawLine(
      _barHook(p.body),
      p.body.hand,
      Props.stroke(p.style.steelDark, 1.8),
    ),
  ],
  middle: [
    (canvas, p) => _Gear.roller(canvas, p.style, const Offset(11.5, 35.4)),
  ],
  front: [(canvas, p) => _Gear.hub(canvas, p.style, p.body.hand)],
  keys: [
    Key(
      0,
      _pulldownPose(lean: -4, bar: const Offset(4.4, 84), shrug: 1.2),
      effort: .3,
      cue: 'Elbows to your pockets',
      ease: Curves.easeInOutCubic,
    ),
    Key(
      .4,
      _pulldownPose(lean: -18, bar: const Offset(-4.8, 54), shrug: -.6),
      effort: 1,
      ease: Curves.linear,
    ),
    Key(
      .5,
      _pulldownPose(lean: -18, bar: const Offset(-4.8, 54), shrug: -.6),
      effort: .95,
      cue: 'Let it rise slowly',
    ),
  ],
);

/// Standing at the cable, elbows glued to the ribs. Only the forearms move.
Pose _pushdownPose(double elbow, {double lean = 14}) => Pose(
  hip: const Offset(-5, 50.1),
  lean: lean,
  nod: 2,
  hand: Bend(-3, elbow),
  handFar: Bend(2, elbow + 2),
  foot: const Reach(-3.5, Bones.ankle),
  footFar: const Reach(1, Bones.ankle),
);

const _pushdownPulley = Offset(24, 92);

/// One end of a pulldown rope: from the cable, through the fist, to its knob.
PropPainter _ropeEnd(Offset Function(Skeleton b) hand, {required bool near}) =>
    (canvas, p) {
      final ring = _ahead(p.body, _pushdownPulley, 7.5);
      final grip = hand(p.body);
      final d = grip - ring;
      final knob = grip + d / math.max(.01, d.distance) * 3.6;
      final color = near ? _Gear.accent(p.style) : _Gear.accentFar(p.style);
      canvas.drawLine(ring, knob, Props.stroke(color, 2));
      canvas.drawCircle(knob, 2.2, Props.fill(color));
      canvas.drawCircle(ring, 1.3, Props.fill(p.style.steel));
    };

final _tricepsPushdown = MotionClip(
  id: 'triceps_pushdown',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-26, -5, 52, 108),
  muscles: {Muscle.triceps},
  behind: [
    _Gear.tower(
      x: 40,
      drop: _pushdownPulley.dx,
      rest: 23,
      to: (b) => _ahead(b, _pushdownPulley, 7.5),
    ),
    _ropeEnd((b) => b.handFar, near: false),
  ],
  middle: [_ropeEnd(_hand, near: true)],
  track: _hand,
  keys: [
    Key(
      0,
      _pushdownPose(112, lean: 13),
      effort: .3,
      cue: 'Elbows still, press down',
      ease: Curves.easeInOutCubic,
    ),
    Key(.38, _pushdownPose(7, lean: 15), effort: 1, ease: Curves.linear),
    Key(.5, _pushdownPose(7, lean: 15), effort: .95, cue: 'Let it rise slowly'),
  ],
);

/// Where a rowed handle is. While [pull] is 0 the arms are long and the handle
/// runs along [level]; at 1 it touches the body, [height] units up the torso.
Offset _rowHandle({
  required Offset hip,
  required double lean,
  required double curl,
  required double level,
  required double height,
  required double pull,
}) {
  Offset up(double degrees) =>
      Offset.fromDirection(math.pi / 2 - degrees * math.pi / 180);
  const half = Bones.torso / 2;
  // Arms hang from a little below the base of the neck.
  final socket = hip + up(lean) * half + up(lean + curl) * (half - 3.4);
  final drop = socket.dy - level;
  const arm = Bones.upperArm + Bones.forearm - .15;
  final long = Offset(socket.dx + math.sqrt(arm * arm - drop * drop), level);
  final body = hip + up(lean) * height + up(lean + 90) * 8.4;
  return Offset.lerp(long, body, pull)!;
}

const _rowPulley = Offset(33, 41);

/// Seated with the feet braced. The back opens first, then the elbows pull; on
/// the way out the arms go first.
Pose _cableRowPose(double t) {
  const hip = Offset(-22, 29.8);
  final back = _swell(t, 0, .32, .6, 1);
  final lean = _mix(15, -6, back);
  final curl = _mix(8, -5, back);
  final handle = _rowHandle(
    hip: hip,
    lean: lean,
    curl: curl,
    level: 43.6,
    height: 10.5,
    pull: _swell(t, .07, .4, .5, .88),
  );
  return Pose(
    hip: hip,
    lean: lean,
    curl: curl,
    nod: -lean * .5,
    hand: Reach(handle.dx, handle.dy),
    foot: const Reach(21.6, 24.5),
    footFar: const Reach(22.4, 27),
    toe: -70,
  );
}

final _cableRow = MotionClip(
  id: 'cable_row',
  seconds: 3,
  stage: const Rect.fromLTRB(-40, -5, 51, 83),
  muscles: {Muscle.lats, Muscle.biceps},
  behind: [
    (canvas, p) {
      final s = p.style;
      final end = _ahead(p.body, _rowPulley, 6);
      final run = (_rowPulley - end).distance - 13;
      final lift = (run * .68).clamp(0.0, 20.0);
      _Gear.tube(canvas, s, const Offset(-34, 1.3), const Offset(49, 1.3));
      _Gear.tube(canvas, s, const Offset(-28, 1.3), const Offset(-28, 20));
      _Gear.tube(canvas, s, const Offset(-14, 1.3), const Offset(-14, 20));
      _Gear.tube(canvas, s, const Offset(28.5, 1.3), const Offset(28.5, 26), 2);
      _Gear.tube(canvas, s, const Offset(48, 1.3), const Offset(48, 68), 3.2);
      _Gear.tube(canvas, s, const Offset(48, 68), const Offset(33, 68), 3.2);
      _Gear.tube(canvas, s, const Offset(33, 68), const Offset(33, 1.3), 2);
      _Gear.pad(
        canvas,
        s,
        const Offset(23, 17),
        const Offset(29.6, 35.2),
        thick: 2.8,
      );
      _Gear.stack(canvas, s, x: 40.4, top: 62, lift: lift);
      _Gear.cable(canvas, s, _rowPulley, end);
      _Gear.pulley(canvas, s, _rowPulley, run);
      _Gear.pad(canvas, s, const Offset(-34, 24.2), const Offset(-9, 24.2));
      canvas.drawLine(end, p.body.hand, Props.stroke(s.steelDark, 1.8));
    },
  ],
  front: [(canvas, p) => _Gear.hub(canvas, p.style, p.body.hand)],
  keys: _steps(
    40,
    _cableRowPose,
    effort: (t) => .3 + .7 * _swell(t, .05, .36, .52, .9),
    cues: [(0, 'Elbows past your ribs'), (.5, 'Reach long, stay tall')],
  ),
);

const _extensionHip = Offset(-12, 37.5);

/// Seated with the knees at the edge of the seat. [shin] is how far the lower
/// legs are lifted: 0 hangs down, 90 is straight out.
Pose _extensionPose(double shin, {double lean = -14}) => Pose(
  hip: _extensionHip,
  lean: lean,
  nod: 10,
  hand: const Reach(-7.5, 34),
  foot: Bend(90, 90 - shin),
  toe: -shin - 6,
);

final _legExtension = MotionClip(
  id: 'leg_extension',
  seconds: 2.8,
  stage: const Rect.fromLTRB(-52, -5, 46, 90),
  muscles: {Muscle.quads},
  behind: [
    (canvas, p) {
      final s = p.style;
      final b = p.body;
      final shin = (b.ankle - b.knee).direction + math.pi / 2;
      _Gear.tube(canvas, s, const Offset(-48, 1.3), const Offset(14, 1.3));
      _Gear.tube(canvas, s, const Offset(-50, 1.3), const Offset(-50, 76), 3.2);
      _Gear.tube(canvas, s, const Offset(-50, 76), const Offset(-36, 76), 3.2);
      _Gear.tube(canvas, s, const Offset(-6, 1.3), const Offset(-6, 28));
      _Gear.stack(
        canvas,
        s,
        x: -41,
        top: 72,
        lift: ((shin + .14) * 14).clamp(0, 30),
      );
      _Gear.tube(canvas, s, const Offset(-27, 56), const Offset(-16, 29), 2);
      _Gear.pad(canvas, s, const Offset(-24.6, 63), const Offset(-18.2, 37));
      _Gear.pad(canvas, s, const Offset(-20, 31.8), const Offset(8, 31.8));
    },
  ],
  middle: [
    (canvas, p) => canvas.drawLine(
      const Offset(-14, 33),
      const Offset(-2.5, 34.6),
      Props.stroke(p.style.steelDark, 1.8),
    ),
  ],
  front: [
    (canvas, p) {
      final s = p.style;
      final b = p.body;
      final along = (b.ankle - b.knee) / Bones.shin;
      final out = Offset(-along.dy, along.dx);
      final roll = b.ankle - along * 2 + out * 6;
      canvas.drawLine(b.knee, roll, Props.stroke(s.steelDark, 2));
      _Gear.hub(canvas, s, b.knee);
      _Gear.roller(canvas, s, roll);
    },
  ],
  track: (b) => b.ankle,
  keys: [
    Key(
      0,
      _extensionPose(-8),
      effort: .3,
      cue: 'Kick up and squeeze',
      ease: Curves.easeInOutCubic,
    ),
    Key(.36, _extensionPose(84, lean: -12), effort: 1, ease: Curves.linear),
    Key(.5, _extensionPose(84, lean: -12), effort: .95, cue: 'Lower slowly'),
  ],
);

/// Direction the sled travels, and the way up along the foot plate.
const _sledRun = Offset(math.sqrt1_2, math.sqrt1_2);
const _sledUp = Offset(-math.sqrt1_2, math.sqrt1_2);
const _pressHip = Offset(-14, 20.5);

/// How far up the plate the ankles are.
const _pressFeet = 9.0;

/// Lying back with the feet on the sled, [reach] units up the rails.
Pose _legPressPose(double reach, {double nod = 14}) {
  final near = _pressHip + _sledRun * reach + _sledUp * _pressFeet;
  final far = near + _sledUp * 2.4;
  return Pose(
    hip: _pressHip,
    lean: -52,
    nod: nod,
    hand: const Reach(-7.4, 22),
    foot: Reach(near.dx, near.dy),
    footFar: Reach(far.dx, far.dy),
    toe: -135,
  );
}

final _legPress = MotionClip(
  id: 'leg_press',
  seconds: 3.2,
  stage: const Rect.fromLTRB(-54, -5, 46, 86),
  muscles: {Muscle.quads, Muscle.glutes},
  behind: [
    (canvas, p) {
      final s = p.style;
      // On the sled, x runs up the rails and y up the foot plate.
      Offset at(double x, double y) => _pressHip + _sledRun * x + _sledUp * y;
      final reach = (p.body.ankle - _pressHip).dx * math.sqrt2 + _pressFeet;
      final sole = reach + Bones.ankle;
      _Gear.tube(canvas, s, const Offset(-40, 1.3), const Offset(44, 1.3));
      _Gear.tube(canvas, s, at(68, -12), Offset(at(68, -12).dx, 1.3), 3);
      _Gear.tube(canvas, s, const Offset(-38, 1.3), const Offset(-38, 28));
      _Gear.tube(canvas, s, const Offset(-38, 28), const Offset(-18, 13));
      _Gear.tube(canvas, s, const Offset(-13, 12), at(6, -12));
      _Gear.tube(canvas, s, at(6, -12), Offset(at(6, -12).dx, 1.3));
      canvas.drawLine(at(6, -12), at(68, -12), Props.stroke(s.steelDark, 2));
      for (final (foot, rail) in const [(0.0, 3.0), (18.0, 15.0)]) {
        _Gear.tube(canvas, s, at(sole + 1, foot), at(sole + rail, -10), 2.4);
        canvas.drawCircle(at(sole + rail, -10), 2, Props.fill(s.steel));
      }
      Props.disc(canvas, at(sole + 13, 4), 11, s.plate);
      _Gear.pad(canvas, s, at(sole, -2), at(sole, 21), thick: 2.8);
      _Gear.pad(canvas, s, const Offset(-47.4, 45.6), const Offset(-38, 38.2));
      _Gear.pad(canvas, s, const Offset(-41, 33.9), const Offset(-20, 17.4));
      _Gear.pad(canvas, s, const Offset(-21, 13.6), const Offset(-5, 16.4));
    },
  ],
  middle: [
    (canvas, p) => canvas.drawLine(
      const Offset(-7.4, 14),
      const Offset(-7.4, 25.6),
      Props.stroke(p.style.steelDark, 1.9),
    ),
  ],
  keys: [
    Key(0, _legPressPose(44.2), effort: .35, cue: 'Lower with control'),
    Key(.48, _legPressPose(28), effort: .8, ease: Curves.linear),
    Key(
      .54,
      _legPressPose(28, nod: 16),
      effort: 1,
      cue: 'Push through your heels',
      ease: Curves.easeInOutCubic,
    ),
    Key(.9, _legPressPose(44.2), effort: .4),
  ],
);

const _crank = Offset(-1.5, 19);
const _crankArm = 8.5;
const _bikeWheel = Offset(25.5, 20.5);

/// The pedal when the crank has turned [turns] clockwise from the top.
Offset _pedal(double turns) =>
    _crank + Offset.fromDirection(math.pi / 2 - turns * 2 * math.pi, _crankArm);

/// How far the heel is lifted: nearly flat on top, toes down at the bottom.
double _pedalPitch(double turns) =>
    10 - 9 * math.cos((turns + .04) * 2 * math.pi);

Pose _ridePose(double t) {
  Reach foot(double turns) {
    final a = _ankleOver(
      _pedal(turns) + const Offset(0, 1),
      _pedalPitch(turns),
      ahead: 6,
    );
    return Reach(a.dx, a.dy);
  }

  // The body gives a little with every push, left and right.
  final push = math.cos(t * 4 * math.pi);
  return Pose(
    hip: Offset(-13 + .3 * push, 61.6 + .35 * push),
    lean: 46 - 1.4 * push,
    nod: -14 + 1.2 * push,
    hand: const Reach(25.5, 61.5),
    handFar: const Reach(27, 62.5),
    foot: foot(t),
    footFar: foot(t + .5),
    toe: _pedalPitch(t),
    toeFar: _pedalPitch(t + .5),
  );
}

void _paintBike(Canvas canvas, PropContext p) {
  final s = p.style;
  const head = Offset(20, 47);
  void crank(double turns, Color arm, Color pedal) {
    final at = _pedal(turns);
    canvas.drawLine(_crank, at, Props.stroke(arm, 2));
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(-_pedalPitch(turns) * math.pi / 180);
    canvas.drawRRect(Props.box(-3, -1, 3, 1, .8), Props.fill(pedal));
    canvas.restore();
  }

  crank(p.phase + .5, _Gear.frame(s), s.pad);
  _Gear.tube(canvas, s, const Offset(-24, 1.3), const Offset(36, 1.3));
  _Gear.tube(canvas, s, const Offset(-18, 1.3), _crank, 3);
  _Gear.tube(canvas, s, const Offset(-13, 54), _crank, 3);
  _Gear.tube(canvas, s, const Offset(-7.5, 37.5), head, 3);
  _Gear.tube(canvas, s, _crank, head, 3);
  _Gear.tube(canvas, s, _bikeWheel, const Offset(31, 1.3), 3);
  Props.disc(
    canvas,
    _bikeWheel,
    14.5,
    s.plate,
    turn: -p.phase * 2 * math.pi * 5 / 3,
  );
  _Gear.tube(canvas, s, head, _bikeWheel, 3);
  _Gear.tube(canvas, s, head, const Offset(22.5, 59), 3);
  canvas.drawPath(
    Path()
      ..moveTo(20, 59.5)
      ..lineTo(29, 60)
      ..quadraticBezierTo(32.6, 60.4, 33, 65),
    Props.stroke(s.steelDark, 2.4),
  );
  canvas.drawRRect(
    Props.box(-20.5, 53.2, -4, 56.4, 1.6),
    Props.fill(s.steelDark),
  );
  canvas.drawCircle(_crank, 3.6, Props.fill(s.steelDark));
  crank(p.phase, s.steel, s.steelDark);
  canvas.drawCircle(_crank, 1.6, Props.fill(s.steel));
}

final _bike = MotionClip(
  id: 'bike',
  seconds: .8,
  stage: const Rect.fromLTRB(-36, -5, 44, 106),
  muscles: {Muscle.quads, Muscle.hamstrings},
  middle: [_BetweenLegs.place(_paintBike)],
  keys: _steps(
    24,
    _ridePose,
    effort: (t) => .45 + .55 * math.max(0, math.sin(t * 2 * math.pi)),
    cues: [(0, 'Smooth circles')],
  ),
);

/// Legs, back, arms on the drive, then the same in reverse.
Pose _rowerPose(double t) {
  final hip = Offset(-3.5 - 25.4 * _swell(t, 0, .25, .58, .99), 25);
  final back = _swell(t, .1, .32, .46, .68);
  final lean = _mix(24, -17, back);
  final curl = _mix(5, -4, back);
  final handle = _rowHandle(
    hip: hip,
    lean: lean,
    curl: curl,
    level: 41,
    height: 15.5,
    pull: _swell(t, .2, .36, .4, .55),
  );
  return Pose(
    hip: hip,
    lean: lean,
    curl: curl,
    nod: -lean * .55,
    hand: Reach(handle.dx, handle.dy),
    foot: const Reach(16, 15),
    footFar: const Reach(17, 17),
    toe: -46,
  );
}

const _fan = Offset(45, 16);

final _rower = MotionClip(
  id: 'rower',
  seconds: 2.2,
  stage: const Rect.fromLTRB(-50, -5, 60, 78),
  muscles: {Muscle.lats, Muscle.quads},
  behind: [
    (canvas, p) {
      final s = p.style;
      final seat = p.body.hip.dx;
      _Gear.tube(canvas, s, const Offset(-43, 1.3), const Offset(-43, 15), 3);
      _Gear.tube(canvas, s, const Offset(-47, 1.3), const Offset(-39, 1.3));
      _Gear.tube(canvas, s, const Offset(38, 1.3), const Offset(52, 1.3));
      _Gear.tube(canvas, s, const Offset(-43, 15), const Offset(40, 15), 3.4);
      _Gear.tube(canvas, s, const Offset(50, 24), const Offset(44, 52), 1.8);
      canvas.drawRRect(Props.box(40, 49, 46, 57, 1.2), Props.fill(s.pad));
      canvas.drawRRect(Props.box(41, 52, 45, 56, .6), Props.fill(s.padTop));
      canvas.drawCircle(_fan, 13.4, Props.fill(s.pad));
      Props.disc(
        canvas,
        _fan,
        11,
        s.plate,
        turn:
            -2 *
            math.pi *
            (4 / 3 * p.phase - .07 * math.cos(p.phase * 2 * math.pi)),
      );
      _Gear.cable(canvas, s, const Offset(42, 32), p.body.hand);
      canvas.drawCircle(const Offset(42, 32), 1.6, Props.fill(s.steelDark));
      for (final dx in const [-4.0, 4.0]) {
        canvas.drawCircle(Offset(seat + dx, 17.6), 1.3, Props.fill(s.steel));
      }
      canvas.drawRRect(
        Props.box(seat - 7.5, 18, seat + 6.5, 20.4, 1.2),
        Props.fill(s.padTop),
      );
      _Gear.pad(
        canvas,
        s,
        const Offset(15.4, 9.4),
        const Offset(28, 22.4),
        thick: 2.6,
      );
    },
  ],
  front: [(canvas, p) => _Gear.hub(canvas, p.style, p.body.hand)],
  track: _hand,
  keys: _steps(
    32,
    _rowerPose,
    effort: (t) => .3 + .7 * _swell(t, 0, .1, .3, .46),
    cues: [(0, 'Legs, back, arms'), (.42, 'Arms, back, legs')],
  ),
);

// ---------------------------------------------------------------------------
// Boxing and ropes
// ---------------------------------------------------------------------------

const _boxSeconds = 1.4;
const _bagHook = Offset(50, 97);
const _bagRadius = 8.0;

/// When the punches land, as a share of the loop.
const _jabAt = .2;
const _crossAt = .455;

/// How hard each punch swings the bag, in radians.
const _hits = [(at: _jabAt, power: .1), (at: _crossAt, power: .36)];

/// How far the bag hangs from straight down, in radians. Every punch sets off a
/// fading swing, and swings from earlier rounds still count.
double _bagSwing(double phase) {
  var angle = 0.0;
  for (final hit in _hits) {
    for (var round = 0; round < 3; round++) {
      final t = (phase - hit.at + round) * _boxSeconds;
      if (t > 0) angle += hit.power * math.exp(-2.6 * t) * math.sin(6 * t);
    }
  }
  return angle;
}

void _paintBag(Canvas canvas, PropContext p) {
  final s = p.style;
  canvas.drawRRect(
    Props.box(40, _bagHook.dy, 60, _bagHook.dy + 3.4, 1),
    Props.fill(_Gear.frame(s)),
  );
  canvas.save();
  canvas.translate(_bagHook.dx, _bagHook.dy);
  canvas.rotate(_bagSwing(p.phase));
  final chain = Props.stroke(s.steel, 1);
  final stripe = Props.fill(_Gear.accent(s));
  canvas.drawLine(Offset.zero, const Offset(0, -6), chain);
  canvas.drawLine(const Offset(0, -6), const Offset(-5.6, -14), chain);
  canvas.drawLine(const Offset(0, -6), const Offset(5.6, -14), chain);
  canvas.drawRRect(
    Props.box(-_bagRadius, -60, _bagRadius, -13, 3.6),
    Props.fill(s.pad),
  );
  canvas.drawRRect(Props.box(-_bagRadius, -21, _bagRadius, -18, 0), stripe);
  canvas.drawRRect(Props.box(-_bagRadius, -54, _bagRadius, -51, 0), stripe);
  canvas.drawCircle(Offset.zero, 1.6, Props.fill(s.steelDark));
  canvas.restore();
}

/// Short lines that burst from the bag where a punch lands.
void _paintImpact(Canvas canvas, PropContext p) {
  const contact = Offset(42, 75.5);
  for (final hit in _hits) {
    final t = (p.phase - hit.at) * _boxSeconds / .16;
    if (t < 0 || t >= 1) continue;
    final paint = Props.stroke(
      p.style.glow.withValues(alpha: 1 - t),
      1.3 * (1 - t * .5),
    );
    for (final turn in const [1.25, 1.75, -1.75, -1.25]) {
      final d = Offset.fromDirection(turn);
      final from = contact + d * (6 + 3 * t);
      canvas.drawLine(from, from + d * (2 + hit.power * 14 * t), paint);
    }
  }
}

void _paintGlove(
  Canvas canvas,
  Offset elbow,
  Offset hand, {
  required Color color,
  required Color cuff,
}) {
  final d = (hand - elbow) / math.max(.01, (hand - elbow).distance);
  canvas.drawLine(
    hand - d * 5.6,
    hand - d * 3,
    Props.stroke(cuff, 5.4)..strokeCap = StrokeCap.butt,
  );
  canvas.drawCircle(hand + d * .8, 4.1, Props.fill(color));
}

/// Boxing stance, lead foot flat and back heel up.
Pose _boxPose({
  required Offset hip,
  required double lean,
  required double curl,
  required double nod,
  required Offset lead,
  required Offset rear,
  required double heel,
}) {
  final back = _ankleOver(const Offset(-7, 0), heel);
  return Pose(
    hip: hip,
    lean: lean,
    curl: curl,
    nod: nod,
    hand: Reach(rear.dx, rear.dy),
    handFar: Reach(lead.dx, lead.dy),
    foot: Reach(back.dx, back.dy),
    footFar: const Reach(11, Bones.ankle),
    toe: heel,
    toeFar: 0,
  );
}

final _guard = _boxPose(
  hip: const Offset(-4, 46),
  lean: 8,
  curl: 15,
  nod: -9,
  lead: const Offset(23, 77),
  rear: const Offset(16, 78.5),
  heel: 16,
);

final _jabCross = MotionClip(
  id: 'jab_cross',
  seconds: _boxSeconds,
  stage: const Rect.fromLTRB(-25, -5, 70, 108),
  muscles: {Muscle.shoulders, Muscle.abs},
  behind: [_paintBag],
  middle: [
    (canvas, p) => _paintGlove(
      canvas,
      p.body.elbowFar,
      p.body.handFar,
      color: _Gear.accentFar(p.style),
      cuff: p.style.far,
    ),
  ],
  front: [
    (canvas, p) => _paintGlove(
      canvas,
      p.body.elbow,
      p.body.hand,
      color: _Gear.accent(p.style),
      cuff: p.style.steel,
    ),
    _paintImpact,
  ],
  keys: [
    Key(0, _guard, effort: .3, cue: 'Snap back to guard'),
    Key(
      .09,
      _boxPose(
        hip: const Offset(-5.4, 45),
        lean: 6,
        curl: 17,
        nod: -8,
        lead: const Offset(20, 76.5),
        rear: const Offset(14.5, 77.5),
        heel: 14,
      ),
      effort: .5,
      ease: Curves.easeInQuad,
    ),
    Key(
      _jabAt,
      _boxPose(
        hip: const Offset(0, 46.2),
        lean: 12,
        curl: 13,
        nod: -10,
        lead: const Offset(37.5, 76),
        rear: const Offset(21.5, 78),
        heel: 24,
      ),
      effort: .85,
      ease: Curves.linear,
    ),
    Key(
      .235,
      _boxPose(
        hip: const Offset(.5, 46.2),
        lean: 12.5,
        curl: 13,
        nod: -10,
        lead: const Offset(38.2, 76),
        rear: const Offset(21.8, 78),
        heel: 24,
      ),
      effort: .85,
    ),
    Key(
      .33,
      _boxPose(
        hip: const Offset(-3, 45.2),
        lean: 7,
        curl: 17,
        nod: -8,
        lead: const Offset(24, 76),
        rear: const Offset(15, 76.5),
        heel: 14,
      ),
      effort: .6,
      ease: Curves.easeInQuad,
    ),
    Key(
      _crossAt,
      _boxPose(
        hip: const Offset(3, 45.6),
        lean: 16,
        curl: 11,
        nod: -14,
        lead: const Offset(28.5, 77),
        rear: const Offset(38.8, 75),
        heel: 48,
      ),
      effort: .95,
      ease: Curves.easeOutSine,
    ),
    Key(
      .52,
      _boxPose(
        hip: const Offset(4, 45.5),
        lean: 18,
        curl: 11,
        nod: -15,
        lead: const Offset(29, 76.5),
        rear: const Offset(43.5, 74.5),
        heel: 54,
      ),
      effort: 1,
      ease: Curves.easeInOutSine,
    ),
    Key(
      .7,
      _boxPose(
        hip: const Offset(-4.6, 45.4),
        lean: 8,
        curl: 16,
        nod: -9,
        lead: const Offset(22, 76.5),
        rear: const Offset(15.5, 78),
        heel: 15,
      ),
      effort: .35,
    ),
  ],
);

const _ropeLow = 31.5;
const _ropeLift = 17.5;

/// Height of a hand in the wave: low at 0, high half a turn later.
double _ropeHand(double turns) => (1 - math.cos(turns * 2 * math.pi)) / 2;

Pose _ropesPose(double t) {
  final near = _ropeHand(t);
  final far = _ropeHand(t + .5);
  // The body dips each time an arm slams down.
  final dip = math.cos(t * 4 * math.pi);
  return Pose(
    hip: Offset(-18, 36 - .7 * dip),
    lean: 34 + 1.6 * dip,
    curl: 5,
    nod: -23,
    hand: Reach(13.2 + 2 * near, _ropeLow + _ropeLift * near),
    handFar: Reach(14.6 + 2 * far, _ropeLow + _ropeLift * far),
    foot: const Reach(-7, Bones.ankle),
    footFar: const Reach(-2.5, Bones.ankle),
  );
}

/// A rope from [hand] to the anchor. Waves leave the hand and run down it.
void _paintRope(
  Canvas canvas,
  Color color,
  Offset hand,
  double turns, {
  required Offset anchor,
}) {
  final path = Path()..moveTo(hand.dx - 3.4, hand.dy - 1.2);
  const count = 44;
  for (var i = 0; i <= count; i++) {
    final s = i / count;
    final left = 1 - s;
    final sag = anchor.dy + (_ropeLow - anchor.dy) * left * left * left;
    final wave = _ropeLift * math.pow(left, .8) * _ropeHand(turns - s * 1.9);
    path.lineTo(
      hand.dx + (anchor.dx - hand.dx) * s,
      i == 0 ? hand.dy : sag + wave,
    );
  }
  canvas.drawPath(path, Props.stroke(color, 2.8));
}

final _battleRopes = MotionClip(
  id: 'battle_ropes',
  seconds: .7,
  stage: const Rect.fromLTRB(-34, -5, 70, 84),
  muscles: {Muscle.shoulders, Muscle.abs},
  behind: [
    (canvas, p) => _paintRope(
      canvas,
      _Gear.accentFar(p.style),
      p.body.handFar,
      p.phase + .5,
      anchor: const Offset(65, 3.6),
    ),
    (canvas, p) {
      canvas.drawRRect(Props.box(61, 0, 69, 6, 1), Props.fill(p.style.pad));
      canvas.drawRRect(
        Props.box(61, 4.4, 69, 6, .8),
        Props.fill(p.style.padTop),
      );
    },
  ],
  middle: [
    (canvas, p) => _paintRope(
      canvas,
      _Gear.accent(p.style),
      p.body.hand,
      p.phase,
      anchor: const Offset(64, 2.2),
    ),
  ],
  keys: _steps(
    24,
    _ropesPose,
    effort: (t) => .7 + .3 * math.cos(t * 4 * math.pi),
    cues: [(0, 'Stay low, make waves')],
  ),
);

// ---------------------------------------------------------------------------
// Mobility
// ---------------------------------------------------------------------------

/// Ankle height when standing on a mat.
const _onMat = Bones.ankle + 1.5;

/// Downward dog to cobra and back. Hands and toes never leave the mat: the
/// hips glide forward, the chest follows, the feet roll over and the eyes
/// arrive last.
Pose _sunPose(double t) {
  final travel = _swell(t, .14, .46, .62, .9);
  final heel = _mix(24, 164, _swell(t, .23, .51, .58, .82));
  // Past a right angle the foot rests on its top, which is a little thicker.
  final over = ((heel - 60) / 100).clamp(0.0, 1.0);
  final ankle = _ankleOver(
    Offset(-30.9 - 2.5 * over, 2.3 + 1.7 * over),
    heel,
    ahead: 9.4,
    below: 2.5,
  );
  return Pose(
    hip: Offset(_mix(-7.4, 23, travel), _mix(42.9, 9, travel)),
    lean: _mix(138, 58, _swell(t, .12, .38, .67, .94)),
    curl: _mix(-5, -60, _swell(t, .28, .5, .6, .8)),
    nod: _mix(8, -16, _swell(t, .2, .54, .62, .88)),
    hand: const Reach(31.4, 3.7),
    foot: Reach(ankle.dx, ankle.dy),
    toe: heel,
  );
}

final _sunFlow = MotionClip(
  id: 'sun_flow',
  seconds: 6,
  stage: const Rect.fromLTRB(-46, -5, 54, 58),
  muscles: {Muscle.lowerBack, Muscle.shoulders},
  behind: [_Gear.mat(left: -45, right: 52)],
  keys: _steps(
    80,
    _sunPose,
    effort: (t) => .55 + .45 * _swell(t, .16, .46, .6, .86),
    cues: [
      (0, 'Hips high'),
      (.14, 'Roll over your toes'),
      (.44, 'Open your chest'),
      (.64, 'Hips high'),
    ],
  ),
);

/// Warrior two, a step to stand tall, and a long step back. The foot lands
/// first, the arms open last, then the hips keep sinking.
Pose _warriorPose(double t) {
  final step = 1 - _swell(t, .36, .58, .74, .96);
  final shift = 1 - _swell(t, .36, .6, .72, .96);
  final height = _swell(t, .34, .58, .72, .96);
  final open = 1 - _swell(t, .4, .64, .76, 1);
  final settle = _swell(t, 0, .3, .34, .6);
  final swing = math.sin(step * math.pi);
  final heel = 40 * math.min(1.0, step * 1.6) + 14 * swing;
  final back = _ankleOver(
    Offset(_mix(29, -39.1, step), 1.5 + 6.5 * swing),
    heel,
  );
  return Pose(
    hip: Offset(
      _mix(18.4, -2.4, shift) + .8 * settle,
      _mix(34, 51.8, height) - 1.8 * settle,
    ),
    lean: 1 - step + 6 * swing - 1.5 * settle,
    hand: Bend(4 + open * 86, 8 - open * 8),
    handFar: Bend(8 - open * 98, 10 - open * 10),
    foot: const Reach(18, _onMat),
    footFar: Reach(back.dx, back.dy),
    toe: 0,
    toeFar: heel,
  );
}

final _warrior = MotionClip(
  id: 'warrior',
  seconds: 5,
  stage: const Rect.fromLTRB(-50, -5, 44, 106),
  muscles: {Muscle.quads, Muscle.shoulders},
  behind: [_Gear.mat(left: -49, right: 36)],
  keys: _steps(
    80,
    _warriorPose,
    effort: (t) => 1 - .8 * _swell(t, .34, .56, .76, 1),
    cues: [
      (0, 'Sink into the front knee'),
      (.36, 'Step together'),
      (.68, 'Step back, open wide'),
    ],
  ),
);

/// 0 in cat, 1 in cow, resting a moment in both. The head follows with a [lag].
double _arch(double t, [double lag = 0]) =>
    (1 - math.sin(math.pi / 2 * math.cos((t - lag) * 2 * math.pi))) / 2;

/// On all fours. Knees, shins and hands stay put, the spine does the moving.
Pose _catCowPose(double t) {
  final arch = _arch(t);
  return Pose(
    hip: Offset(_mix(-11.5, -12.6, arch), 29.4),
    lean: _mix(52, 104, arch),
    curl: _mix(60, -54, arch),
    nod: _mix(38, -22, _arch(t, .07)),
    shrug: .9 * arch,
    hand: const Reach(15.5, 3.9),
    handFar: const Reach(16.7, 3.9),
    foot: const Reach(-35, 4.6),
    toe: 164,
  );
}

final _catCow = MotionClip(
  id: 'cat_cow',
  seconds: 4.5,
  stage: const Rect.fromLTRB(-49, -5, 36, 58),
  muscles: {Muscle.abs, Muscle.lowerBack},
  behind: [_Gear.mat(left: -49, right: 30)],
  keys: _steps(
    60,
    _catCowPose,
    effort: (t) => .65 + .35 * math.cos(t * 4 * math.pi),
    cues: [
      (0, 'Round your back'),
      (.12, 'Drop your belly, look up'),
      (.62, 'Round your back'),
    ],
  ),
);

/// Reach, fold, hang, roll up. The hips lead on the way down and the head comes
/// up last.
Pose _foldPose(double t) {
  final fold = _swell(t, .2, .48, .64, .92);
  final round = _swell(t, .33, .52, .7, 1);
  final sink = _swell(t, .5, .6, .62, .74);
  final reach = _swell(t, 0, .18, .2, .36);
  final arms = Bend(
    4 + 165 * _ramp(t, 0, .2) - 179 * _ramp(t, .24, .5) + 10 * _ramp(t, .7, 1),
    9 - 5 * reach + 7 * fold + 9 * sink,
  );
  return Pose(
    hip: Offset(-1 + reach - 7.4 * fold, 50.3 - .4 * fold),
    lean: 1 - 5 * reach + 113 * fold + 2 * sink,
    curl: -5 * reach + 43 * round + 2 * sink,
    nod: -12 * reach - 4 * round + 4 * sink,
    hand: arms,
    handFar: Bend(arms.root + 3, arms.joint),
    foot: const Reach(-1.5, Bones.ankle),
    footFar: const Reach(1.6, Bones.ankle),
  );
}

final _forwardFold = MotionClip(
  id: 'forward_fold',
  seconds: 5,
  stage: const Rect.fromLTRB(-30, -5, 52, 110),
  muscles: {Muscle.hamstrings},
  keys: _steps(
    80,
    _foldPose,
    effort: (t) => .1 + .9 * _swell(t, .24, .5, .66, .92),
    cues: [
      (0, 'Reach up tall'),
      (.2, 'Fold from your hips'),
      (.64, 'Roll up slowly'),
    ],
  ),
);

// ---------------------------------------------------------------------------
// Dance and gestures
// ---------------------------------------------------------------------------

/// A front-view pose as seen in a mirror. All four limbs must be given.
Pose _mirrored(Pose p) {
  Limb across(Limb limb) => switch (limb) {
    Reach(:final x, :final y, :final flip) => Reach(-x, y, flip: flip),
    Bend() => limb,
  };
  return Pose(
    hip: Offset(-p.hip.dx, p.hip.dy),
    lean: -p.lean,
    curl: -p.curl,
    nod: -p.nod,
    hand: across(p.handFar!),
    handFar: across(p.hand),
    foot: across(p.footFar!),
    footFar: across(p.foot),
    shrug: p.shrug,
  );
}

const _armUp = Bend(146, 4);
const _armOnHip = Bend(52, -118);
const _armGathered = Bend(36, -98);

/// Arrives with a small overshoot, like a dancer hitting the beat.
const _hit = Cubic(.3, .8, .45, 1.14);

/// Half of the step-touch: from the pose on the left, through a dip with the
/// arms gathered, to just before the pose on the right.
final _danceSteps = [
  Key(
    0,
    _mirrored(
      const Pose(
        hip: Offset(9, 48.6),
        lean: -7,
        curl: -5,
        nod: 15,
        hand: _armUp,
        handFar: _armOnHip,
        foot: Reach(14, Bones.ankle),
        footFar: Reach(1, Bones.ankle + .6),
      ),
    ),
    effort: 1,
  ),
  const Key(
    .12,
    Pose(
      hip: Offset(-5, 49.8),
      lean: 3,
      nod: -5,
      hand: Bend(43, -108),
      handFar: Bend(94, -46),
      foot: Reach(6, Bones.ankle + 5.5),
      footFar: Reach(-14, Bones.ankle),
    ),
    effort: .5,
  ),
  const Key(
    .25,
    Pose(
      hip: Offset(1.5, 45.2),
      hand: _armGathered,
      handFar: _armGathered,
      foot: Reach(14, Bones.ankle),
      footFar: Reach(-14, Bones.ankle),
    ),
    effort: .9,
    ease: Curves.easeInSine,
  ),
  const Key(
    .36,
    Pose(
      hip: Offset(7, 49.6),
      lean: -3,
      nod: 5,
      hand: Bend(92, -42),
      handFar: Bend(44, -108),
      foot: Reach(14, Bones.ankle),
      footFar: Reach(-4, Bones.ankle + 5.5),
    ),
    effort: .5,
    ease: _hit,
  ),
];

final _dance = MotionClip(
  id: 'dance',
  seconds: 1.6,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-49, -5, 49, 106),
  muscles: {Muscle.quads, Muscle.calves},
  keys: [
    ..._danceSteps,
    for (final k in _danceSteps)
      Key(k.at + .5, _mirrored(k.pose), ease: k.ease, effort: k.effort),
  ],
);

const _armAtRest = Bend(13, -4);
const _handOnHip = Bend(50, -112);

/// Standing at ease, facing you. [arm] is the one that waves.
Pose _greeting({
  Offset hip = const Offset(0, 50.3),
  double lean = 0,
  double nod = 0,
  double shrug = 0,
  Bend arm = _armAtRest,
  Bend other = _armAtRest,
}) => Pose(
  hip: hip,
  lean: lean,
  nod: nod,
  shrug: shrug,
  hand: arm,
  handFar: other,
  foot: const Reach(7.5, Bones.ankle),
  footFar: const Reach(-9, Bones.ankle),
);

final _wave = MotionClip(
  id: 'wave',
  seconds: 3.2,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-36, -5, 44, 105),
  keys: [
    Key(0, _greeting()),
    // A small dip, looking away, before the arm flies up.
    Key(
      .08,
      _greeting(
        hip: const Offset(-1.2, 48.6),
        lean: 2.5,
        nod: -7,
        arm: const Bend(3, 16),
        other: const Bend(19, -12),
      ),
      ease: Curves.easeInOut,
    ),
    Key(
      .21,
      _greeting(
        hip: const Offset(2.4, 50.2),
        lean: -6,
        nod: 14,
        shrug: .9,
        arm: const Bend(124, 24),
        other: _handOnHip,
      ),
      effort: 1,
    ),
    // Five swings of the forearm, with the head and hips in time.
    for (var i = 0; i < 5; i++)
      Key(
        .285 + i * .078,
        _greeting(
          hip: Offset(2.2, i.isEven ? 49.5 : 50.1),
          lean: i.isEven ? -4 : -5,
          nod: i.isEven ? 7 : 12,
          shrug: .6,
          arm: i.isEven ? const Bend(113, 98) : const Bend(119, 34),
          other: _handOnHip,
        ),
        effort: .8,
      ),
    Key(
      .76,
      _greeting(
        hip: const Offset(-.5, 49.6),
        lean: .8,
        nod: -2.5,
        arm: const Bend(6, 8),
        other: const Bend(9, 2),
      ),
    ),
    Key(.87, _greeting(arm: const Bend(15, -5), other: const Bend(14, -5))),
  ],
);

Pose _cheer({
  required double hip,
  required Bend arms,
  Reach foot = const Reach(8.5, Bones.ankle),
  Reach footFar = const Reach(-8.5, Bones.ankle),
  double lean = 0,
  double nod = 0,
  double shrug = 0,
}) => Pose(
  hip: Offset(0, hip),
  lean: lean,
  nod: nod,
  shrug: shrug,
  hand: arms,
  handFar: arms,
  foot: foot,
  footFar: footFar,
);

/// When the feet touch down again, as a share of the loop.
const _landing = .47;

/// Chalk kicked up by the landing.
void _paintDust(Canvas canvas, PropContext p) {
  final t = (p.phase - _landing) / .2;
  if (t <= 0 || t >= 1) return;
  final out = 1 - (1 - t) * (1 - t);
  final paint = Props.fill(p.style.steel.withValues(alpha: .5 * (1 - t)));
  for (final side in const [-1.0, 1.0]) {
    for (final (x, y, r) in const [(13.0, 1.8, 2.2), (17.0, 3.2, 1.7)]) {
      canvas.drawCircle(
        Offset(side * (x + 9 * out), y * (1 + out)),
        r * (1 + .8 * out),
        paint,
      );
    }
  }
}

final _celebrate = MotionClip(
  id: 'celebrate',
  seconds: 2,
  view: FigureView.front,
  stage: const Rect.fromLTRB(-40, -5, 40, 116),
  front: [_paintDust],
  keys: [
    Key(0, _cheer(hip: 50, arms: const Bend(16, 20))),
    // Load up, fists at the shoulders.
    Key(
      .15,
      _cheer(hip: 43.6, arms: const Bend(30, 128), nod: -4),
      ease: Curves.easeInQuad,
    ),
    Key(
      .25,
      _cheer(hip: 49.4, arms: const Bend(104, 64), shrug: .6),
      ease: Curves.easeOutQuad,
    ),
    Key(
      .36,
      _cheer(
        hip: 58.2,
        arms: const Bend(146, 14),
        foot: const Reach(15, 18),
        footFar: const Reach(-10, 13.5),
        lean: -4,
        nod: 10,
        shrug: 1,
      ),
      effort: 1,
      ease: Curves.easeInQuad,
    ),
    Key(
      _landing,
      _cheer(hip: 49.4, arms: const Bend(150, 12), nod: 6, shrug: 1),
      ease: Curves.easeOutCubic,
    ),
    // Soft knees on landing, then one more pump of the fists.
    Key(.55, _cheer(hip: 45, arms: const Bend(106, 96), nod: 1)),
    Key(.67, _cheer(hip: 50.3, arms: const Bend(157, 8), nod: -9, shrug: 1.2)),
    Key(
      .76,
      _cheer(hip: 49.8, arms: const Bend(144, 34), nod: -6, shrug: .5),
      ease: Curves.easeInSine,
    ),
    // Elbows lead on the way down.
    Key(
      .86,
      _cheer(hip: 49.9, arms: const Bend(62, 84), nod: -2),
      ease: Curves.easeOutSine,
    ),
  ],
);

/// Elbows resting on the knees. [lean] and [curl] go in pairs that keep the
/// elbows in place while the back swells and sinks.
Pose _restPose({
  required double lean,
  required double curl,
  required double upperArm,
  required double nod,
  double dangle = 0,
}) => Pose(
  hip: const Offset(-13, 29.7),
  lean: lean,
  curl: curl,
  nod: nod,
  hand: Bend(upperArm, 18 + dangle),
  handFar: Bend(upperArm + 3, 22 + dangle),
  foot: const Reach(10.6, Bones.ankle),
  footFar: const Reach(14, Bones.ankle),
);

/// A towel around the neck, its end hanging over the chest.
void _paintTowel(Canvas canvas, PropContext p) {
  final b = p.body;
  final nape = b.shoulder + b.up * 1.4 - b.ahead * 3.2;
  final front = b.shoulder + b.ahead * 3.4 - b.up * 1.6;
  final sway = math.sin(p.phase * 4 * math.pi) * .5;
  final end = front + Offset(1.6 + sway, -13);
  canvas.drawPath(
    Path()
      ..moveTo(nape.dx, nape.dy)
      ..quadraticBezierTo(
        b.shoulder.dx,
        b.shoulder.dy + 2.6,
        front.dx,
        front.dy,
      )
      ..quadraticBezierTo(front.dx + 2, front.dy - 5, end.dx, end.dy),
    Props.stroke(p.style.band, 4.2),
  );
}

void _paintBottle(Canvas canvas, PropContext p) {
  final s = p.style;
  canvas.drawRRect(Props.box(-29.4, 32, -26.6, 36.4, .7), Props.fill(s.steel));
  canvas.drawRRect(Props.box(-30.6, 24, -25.4, 33.8, 1.5), Props.fill(s.band));
}

final _sitRest = MotionClip(
  id: 'sit_rest',
  seconds: 4.6,
  stage: const Rect.fromLTRB(-40, -5, 34, 80),
  behind: [Props.bench(left: -34, right: 4), _paintBottle],
  middle: [_paintTowel],
  keys: [
    Key(0, _restPose(lean: 18.2, curl: 40.6, upperArm: 23, nod: 2)),
    Key(
      .2,
      _restPose(lean: 27, curl: 22, upperArm: 18.5, nod: -4, dangle: 3),
      effort: .5,
    ),
    Key(.42, _restPose(lean: 18.2, curl: 40.6, upperArm: 23, nod: 2)),
    Key(
      .62,
      _restPose(lean: 30, curl: 14, upperArm: 17.6, nod: -32, dangle: 4),
      effort: 1,
    ),
    Key(
      .76,
      _restPose(lean: 29, curl: 17, upperArm: 18, nod: -28, dangle: 2),
      effort: .8,
    ),
  ],
);
