import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/animation.dart';

import '../../domain/muscle.dart';
import '../theme/palette.dart';
import '../theme/plates.dart';

/// The athlete's skeleton and how it is posed.
///
/// Units: a standing athlete is about 95 units tall. The floor is y = 0, up is
/// positive, and in side view the athlete faces right (+x).
abstract final class Bones {
  static const ankle = 4.0;
  static const shin = 23.0;
  static const thigh = 24.0;
  static const torso = 28.0;
  static const neck = 5.0;
  static const head = 6.3;
  static const upperArm = 15.5;
  static const forearm = 15.5;

  /// Hip height when standing straight.
  static const stand = ankle + shin + thigh - .4;

  /// Half the width of the shoulders and hips in front view.
  static const shoulderHalf = 9.6;
  static const hipHalf = 4.6;
}

/// Where an arm or a leg goes.
sealed class Limb {
  const Limb();

  static Limb lerp(Limb a, Limb b, double t) => switch ((a, b)) {
    (final Reach a, final Reach b) => Reach(
      a.x + (b.x - a.x) * t,
      a.y + (b.y - a.y) * t,
      flip: t < .5 ? a.flip : b.flip,
    ),
    (final Bend a, final Bend b) => Bend(
      a.root + (b.root - a.root) * t,
      a.joint + (b.joint - a.joint) * t,
    ),
    _ => t < .5 ? a : b,
  };
}

/// Puts the hand or ankle at a point; the elbow or knee works itself out.
/// Best when something stays planted or travels in a straight line.
class Reach extends Limb {
  const Reach(this.x, this.y, {this.flip = false});

  final double x;
  final double y;

  /// Bends the joint the other way. By default knees point forward and elbows
  /// point back (side view), or both point outward (front view).
  final bool flip;
}

/// Sets joint angles in degrees. Best when the hand or foot travels in an arc.
class Bend extends Limb {
  const Bend(this.root, [this.joint = 0]);

  /// Angle of the upper arm or thigh. 0 hangs straight down, 90 points forward
  /// (outward in front view), 180 points up.
  final double root;

  /// How far the elbow or knee is flexed. 0 is straight.
  final double joint;
}

/// One pose. In side view [hand] and [foot] are the near limbs and [handFar]
/// and [footFar] the far ones. In front view they are the athlete's limbs on the
/// right and left of the picture, and left out far limbs mirror the near ones.
class Pose {
  const Pose({
    required this.hip,
    this.lean = 0,
    this.curl = 0,
    this.nod = 0,
    required this.hand,
    this.handFar,
    required this.foot,
    this.footFar,
    this.toe = 0,
    this.toeFar,
    this.shrug = 0,
  });

  /// Centre of the pelvis.
  final Offset hip;

  /// Torso angle in degrees. 0 is upright, 90 is face down and horizontal, -90
  /// lies on the back with the head to the left.
  final double lean;

  /// Rounds the spine, in degrees. Positive curls forward.
  final double curl;

  /// Head pitch against the torso. Positive looks down.
  final double nod;
  final Limb hand;
  final Limb? handFar;
  final Limb foot;
  final Limb? footFar;

  /// Foot pitch in degrees. Positive points the toes down (heel up).
  final double toe;
  final double? toeFar;

  /// Lifts the shoulders, in units.
  final double shrug;

  Pose copyWith({
    Offset? hip,
    double? lean,
    double? curl,
    double? nod,
    Limb? hand,
    Limb? handFar,
    Limb? foot,
    Limb? footFar,
    double? toe,
    double? toeFar,
    double? shrug,
  }) => Pose(
    hip: hip ?? this.hip,
    lean: lean ?? this.lean,
    curl: curl ?? this.curl,
    nod: nod ?? this.nod,
    hand: hand ?? this.hand,
    handFar: handFar ?? this.handFar,
    foot: foot ?? this.foot,
    footFar: footFar ?? this.footFar,
    toe: toe ?? this.toe,
    toeFar: toeFar ?? this.toeFar,
    shrug: shrug ?? this.shrug,
  );

  /// The same pose with near and far limbs swapped, for the second half of a
  /// stride.
  Pose get swapped => Pose(
    hip: hip,
    lean: lean,
    curl: curl,
    nod: nod,
    hand: handFar ?? hand,
    handFar: hand,
    foot: footFar ?? foot,
    footFar: foot,
    toe: toeFar ?? toe,
    toeFar: toe,
    shrug: shrug,
  );

  static Pose lerp(Pose a, Pose b, double t) {
    double n(double x, double y) => x + (y - x) * t;
    // A far limb that is left out in both poses keeps following the near one.
    Limb? far(Limb a, Limb? aFar, Limb b, Limb? bFar) =>
        aFar == null && bFar == null
        ? null
        : Limb.lerp(aFar ?? a, bFar ?? b, t);
    return Pose(
      hip: Offset.lerp(a.hip, b.hip, t)!,
      lean: n(a.lean, b.lean),
      curl: n(a.curl, b.curl),
      nod: n(a.nod, b.nod),
      hand: Limb.lerp(a.hand, b.hand, t),
      handFar: far(a.hand, a.handFar, b.hand, b.handFar),
      foot: Limb.lerp(a.foot, b.foot, t),
      footFar: far(a.foot, a.footFar, b.foot, b.footFar),
      toe: n(a.toe, b.toe),
      toeFar: n(a.toeFar ?? a.toe, b.toeFar ?? b.toe),
      shrug: n(a.shrug, b.shrug),
    );
  }
}

/// A [pose] at moment [at] (0 to 1 of the loop).
class Key {
  const Key(
    this.at,
    this.pose, {
    this.ease = Curves.easeInOutSine,
    this.effort = 0,
    this.cue,
  });

  final double at;
  final Pose pose;

  /// Easing on the way from this key to the next one.
  final Curve ease;

  /// How hard the target muscles work here, 0 to 1. Drives their glow.
  final double effort;

  /// A word of coaching shown from here on, such as "Drive up".
  final String? cue;
}

enum FigureView { side, front }

/// Draws equipment. [phase] is 0 to 1 through the loop.
typedef PropPainter = void Function(Canvas canvas, PropContext p);

class PropContext {
  const PropContext(this.body, this.phase, this.style);

  final Skeleton body;
  final double phase;
  final FigureStyle style;
}

/// A looping movement: poses in time, the equipment around them and the muscles
/// they train.
class MotionClip {
  const MotionClip({
    required this.id,
    required this.keys,
    required this.seconds,
    this.view = FigureView.side,
    this.stage = const Rect.fromLTRB(-48, -6, 48, 104),
    this.muscles = const {},
    this.behind = const [],
    this.middle = const [],
    this.front = const [],
    this.track,
    this.stride = false,
  });

  final String id;

  /// In order of time. The first must be at 0 and the loop returns to it.
  final List<Key> keys;
  final double seconds;
  final FigureView view;

  /// The part of the world to show, in units with y up: left, bottom, right,
  /// top. Written as `Rect.fromLTRB(left, bottom, right, top)`.
  final Rect stage;
  final Set<Muscle> muscles;

  /// Equipment behind the athlete, between torso and near arm, and in front.
  final List<PropPainter> behind;
  final List<PropPainter> middle;
  final List<PropPainter> front;

  /// The point whose path is traced, usually the bar.
  final Offset Function(Skeleton body)? track;

  /// The keys describe one step. The second half repeats them with near and far
  /// limbs swapped.
  final bool stride;

  (Pose, double effort, String? cue) at(double phase) {
    var t = phase - phase.floorToDouble();
    var swap = false;
    if (stride) {
      t *= 2;
      if (t >= 1) {
        t -= 1;
        swap = true;
      }
    }
    var i = keys.length - 1;
    while (i > 0 && keys[i].at > t) {
      i--;
    }
    final a = keys[i];
    final last = i == keys.length - 1;
    final b = last ? keys.first : keys[i + 1];
    final end = last ? 1.0 : b.at;
    final span = end - a.at;
    final local = span <= 0 ? 0.0 : ((t - a.at) / span).clamp(0.0, 1.0);
    final e = a.ease.transform(local);
    final next = last && stride ? b.pose.swapped : b.pose;
    final pose = Pose.lerp(a.pose, next, e);
    String? cue;
    for (var j = i; j >= 0 && cue == null; j--) {
      cue = keys[j].cue;
    }
    return (
      swap ? pose.swapped : pose,
      a.effort + (b.effort - a.effort) * e,
      cue,
    );
  }

  Skeleton skeletonAt(double phase) => Skeleton.solve(at(phase).$1, view);
}

/// Every joint of a pose in world units.
class Skeleton {
  Skeleton._({
    required this.view,
    required this.hip,
    required this.spine,
    required this.shoulder,
    required this.head,
    required this.headAngle,
    required this.hipNear,
    required this.hipFar,
    required this.shoulderNear,
    required this.shoulderFar,
    required this.elbow,
    required this.elbowFar,
    required this.hand,
    required this.handFar,
    required this.knee,
    required this.kneeFar,
    required this.ankle,
    required this.ankleFar,
    required this.toe,
    required this.toeFar,
  });

  factory Skeleton.solve(Pose p, FigureView view) {
    final front = view == FigureView.front;
    final lean = p.lean * math.pi / 180;
    final curl = p.curl * math.pi / 180;
    Offset up(double a) => Offset(math.sin(a), math.cos(a));
    final spine = p.hip + up(lean) * (Bones.torso * .5);
    final shoulder =
        spine + up(lean + curl) * (Bones.torso * .5) + Offset(0, p.shrug);
    final headAngle = lean + curl * 1.15 + p.nod * math.pi / 180;
    final head = shoulder + up(headAngle) * (Bones.neck + Bones.head * .92);

    final across = front
        ? Offset(math.cos(lean), -math.sin(lean))
        : Offset.zero;
    // Arms hang from a little below the base of the neck.
    final socket = shoulder - up(lean + curl) * (front ? 2.2 : 3.4);
    final sNear = socket + across * Bones.shoulderHalf;
    final sFar = socket - across * Bones.shoulderHalf;
    final hNear = p.hip + (front ? across * Bones.hipHalf : Offset.zero);
    final hFar = p.hip - (front ? across * Bones.hipHalf : Offset.zero);

    final mirror = front && p.handFar == null;
    final mirrorFoot = front && p.footFar == null;
    final (elbow, hand) = _limb(
      p.hand,
      sNear,
      Bones.upperArm,
      Bones.forearm,
      side: front ? -1 : 1,
      arm: true,
      front: front,
    );
    final (elbowFar, handFar) = mirror
        ? (_flipX(elbow, p.hip.dx), _flipX(hand, p.hip.dx))
        : _limb(
            p.handFar ?? p.hand,
            sFar,
            Bones.upperArm,
            Bones.forearm,
            side: 1,
            arm: true,
            front: front,
            left: front,
          );
    final (knee, ankle) = _limb(
      p.foot,
      hNear,
      Bones.thigh,
      Bones.shin,
      side: front ? -1 : -1,
      arm: false,
      front: front,
    );
    final (kneeFar, ankleFar) = mirrorFoot
        ? (_flipX(knee, p.hip.dx), _flipX(ankle, p.hip.dx))
        : _limb(
            p.footFar ?? p.foot,
            hFar,
            Bones.thigh,
            Bones.shin,
            side: front ? 1 : -1,
            arm: false,
            front: front,
            left: front,
          );
    return Skeleton._(
      view: view,
      hip: p.hip,
      spine: spine,
      shoulder: shoulder,
      head: head,
      headAngle: headAngle,
      hipNear: hNear,
      hipFar: hFar,
      shoulderNear: sNear,
      shoulderFar: sFar,
      elbow: elbow,
      elbowFar: elbowFar,
      hand: hand,
      handFar: handFar,
      knee: knee,
      kneeFar: kneeFar,
      ankle: ankle,
      ankleFar: ankleFar,
      toe: p.toe,
      toeFar: p.toeFar ?? p.toe,
    );
  }

  static Offset _flipX(Offset o, double about) =>
      Offset(2 * about - o.dx, o.dy);

  static (Offset joint, Offset end) _limb(
    Limb limb,
    Offset root,
    double a,
    double b, {
    required double side,
    required bool arm,
    required bool front,
    bool left = false,
  }) {
    switch (limb) {
      case Bend(root: final r, :final joint):
        final sign = left ? -1.0 : 1.0;
        Offset dir(double deg) {
          final t = deg * math.pi / 180;
          return Offset(math.sin(t) * sign, -math.cos(t));
        }

        final j = root + dir(r) * a;
        // Elbows fold forward, knees fold back.
        return (j, j + dir(arm ? r + joint : r - joint) * b);
      case Reach(:final x, :final y, :final flip):
        final target = Offset(x, y);
        var d = target - root;
        final dist = d.distance.clamp((a - b).abs() + .05, a + b - .02);
        if (d.distance < 1e-6) d = const Offset(0, -1);
        final u = d / d.distance;
        final cosA = ((a * a + dist * dist - b * b) / (2 * a * dist)).clamp(
          -1.0,
          1.0,
        );
        final turn = math.acos(cosA) * side * (flip ? -1 : 1) * -1;
        final j =
            root +
            Offset(
                  u.dx * math.cos(turn) - u.dy * math.sin(turn),
                  u.dx * math.sin(turn) + u.dy * math.cos(turn),
                ) *
                a;
        return (j, root + u * dist);
    }
  }

  final FigureView view;
  final Offset hip;

  /// Middle of the back.
  final Offset spine;

  /// Base of the neck.
  final Offset shoulder;
  final Offset head;

  /// Radians from upright, positive forward.
  final double headAngle;
  final Offset hipNear;
  final Offset hipFar;
  final Offset shoulderNear;
  final Offset shoulderFar;
  final Offset elbow;
  final Offset elbowFar;
  final Offset hand;
  final Offset handFar;
  final Offset knee;
  final Offset kneeFar;
  final Offset ankle;
  final Offset ankleFar;

  /// Foot pitch in degrees.
  final double toe;
  final double toeFar;

  /// Unit vector from hips to neck.
  Offset get up {
    final d = shoulder - hip;
    return d / math.max(.001, d.distance);
  }

  /// Unit vector out of the chest, in side view.
  Offset get ahead => Offset(up.dy, -up.dx);
}

/// Colours the figure and its equipment are drawn in.
class FigureStyle {
  const FigureStyle({
    required this.near,
    required this.far,
    required this.glow,
    required this.band,
    required this.steel,
    required this.steelDark,
    required this.pad,
    required this.padTop,
    required this.floorLine,
    required this.shadow,
    required this.gap,
    required this.plate,
  });

  /// For the dark gym floor.
  factory FigureStyle.onFloor(KPalette k) => FigureStyle(
    near: const Color(0xFFF1F4F6),
    far: const Color(0xFF858E99),
    glow: k.colourless
        ? const Color(0xFF97A1AC)
        : k.plate == Plate.white
        ? const Color(0xFFFFB02E)
        : k.accent,
    band: k.plate == Plate.white ? const Color(0xFF69727D) : k.accent,
    steel: const Color(0xFFB9C1CA),
    steelDark: const Color(0xFF6C7580),
    pad: const Color(0xFF343A42),
    padTop: const Color(0xFF4A515B),
    floorLine: const Color(0xFF4A515B),
    shadow: const Color(0x73000000),
    gap: const Color(0xFFBCC3CB),
    plate: k.plate == Plate.white ? Plate.steel : k.plate,
  );

  /// For light or dark cards.
  factory FigureStyle.onSurface(KPalette k) => k.isDark
      ? FigureStyle.onFloor(k)
      : FigureStyle(
          near: const Color(0xFF262B32),
          far: const Color(0xFF9AA3AE),
          glow: k.colourless
              ? const Color(0xFF7E8894)
              : k.plate == Plate.white
              ? const Color(0xFFF0980C)
              : k.accent,
          band: k.plate == Plate.white ? const Color(0xFFC3CAD2) : k.accent,
          steel: const Color(0xFF8A939E),
          steelDark: const Color(0xFF5B646F),
          pad: const Color(0xFFC3CAD2),
          padTop: const Color(0xFFD9DEE3),
          floorLine: const Color(0xFFBCC4CC),
          shadow: const Color(0x24000000),
          gap: const Color(0xFF4A515B),
          plate: k.plate == Plate.white ? Plate.steel : k.plate,
        );

  /// Near side of the body, and the far side.
  final Color near;
  final Color far;

  /// Working muscles and the bar path.
  final Color glow;

  /// The headband.
  final Color band;

  /// Bars, frames, cables.
  final Color steel;
  final Color steelDark;

  /// Benches, seats, boxes: body and top face.
  final Color pad;
  final Color padTop;
  final Color floorLine;
  final Color shadow;

  /// Shade a limb casts on the body behind it.
  final Color gap;

  /// Colour of the weights.
  final Plate plate;
}
