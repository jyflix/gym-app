import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../domain/muscle.dart';
import 'rig.dart';

/// Draws a [MotionClip] at one moment.
class FigurePainter extends CustomPainter {
  FigurePainter({
    required this.clip,
    required this.phase,
    required this.style,
    this.showTrack = false,
    this.showFloor = true,
    this.glow = true,
  }) : super(repaint: phase);

  final MotionClip clip;
  final Animation<double> phase;
  final FigureStyle style;
  final bool showTrack;
  final bool showFloor;
  final bool glow;

  static final Map<MotionClip, List<Offset>> _tracks = {};

  @override
  void paint(Canvas canvas, Size size) {
    final v = phase.value;
    final (pose, effort, _) = clip.at(v);
    final b = Skeleton.solve(pose, clip.view);
    final s = clip.stage;
    final w = s.width.abs();
    final h = (s.bottom - s.top).abs();
    final low = math.min(s.top, s.bottom);
    final scale = math.min(size.width / w, size.height / h);
    canvas.save();
    // World to canvas: centred, standing on the bottom edge, y up.
    canvas.translate(
      size.width / 2 - (s.left + w / 2) * scale,
      size.height + low * scale,
    );
    canvas.scale(scale, -scale);

    final props = PropContext(b, v, style);
    if (showFloor) _floor(canvas, b, size.width / scale, s.left + w / 2);
    if (showTrack && clip.track != null) _track(canvas, b);
    for (final p in clip.behind) {
      p(canvas, props);
    }
    clip.view == FigureView.side
        ? _side(canvas, b, effort, props)
        : _front(canvas, b, effort, props);
    for (final p in clip.front) {
      p(canvas, props);
    }
    canvas.restore();
  }

  Paint _fill(Color c) => Paint()..color = c;

  void _floor(Canvas canvas, Skeleton b, double width, double centre) {
    canvas.drawRect(
      Rect.fromLTRB(centre - width / 2, -.8, centre + width / 2, 0),
      _fill(style.floorLine),
    );
    final low = math.min(
      math.min(b.ankle.dy, b.ankleFar.dy),
      math.min(b.hand.dy, b.hip.dy),
    );
    final lift = ((low - Bones.ankle) / 30).clamp(0.0, 1.0);
    final xs = [b.ankle.dx, b.ankleFar.dx, b.hip.dx];
    final left = xs.reduce(math.min) - 8;
    final right = xs.reduce(math.max) + 11;
    canvas.drawOval(
      Rect.fromLTRB(left + lift * 8, -3.4, right - lift * 8, .4),
      _fill(style.shadow.withValues(alpha: style.shadow.a * (1 - lift * .7))),
    );
  }

  void _track(Canvas canvas, Skeleton b) {
    final points = _tracks.putIfAbsent(
      clip,
      () => [for (var i = 0; i < 90; i++) clip.track!(clip.skeletonAt(i / 90))],
    );
    final dot = _fill(style.glow.withValues(alpha: .75));
    Offset? last;
    for (final p in points) {
      if (last != null && (p - last).distance < 2.6) continue;
      canvas.drawCircle(p, .62, dot);
      last = p;
    }
  }

  /// A tapered limb segment with round ends.
  Path _bone(Offset a, Offset b, double ra, double rb) {
    final d = b - a;
    final len = d.distance;
    final path = Path()
      ..addOval(Rect.fromCircle(center: a, radius: ra))
      ..addOval(Rect.fromCircle(center: b, radius: rb));
    if (len < .01) return path;
    final n = Offset(-d.dy, d.dx) / len;
    final quad = [a + n * ra, b + n * rb, b - n * rb, a - n * ra];
    // Keep every contour turning the same way, or the overlaps cancel out.
    path.addPath(Path()..addPolygon(quad.reversed.toList(), true), Offset.zero);
    return path;
  }

  void _drawBone(
    Canvas c,
    Offset a,
    Offset b,
    double ra,
    double rb,
    Color col,
  ) {
    final d = b - a;
    final len = d.distance;
    final p = _fill(col);
    c.drawCircle(a, ra, p);
    c.drawCircle(b, rb, p);
    if (len < .01) return;
    final n = Offset(-d.dy, d.dx) / len;
    c.drawPath(
      Path()
        ..addPolygon([a + n * ra, b + n * rb, b - n * rb, a - n * ra], true),
      p,
    );
  }

  /// A muscle belly along a segment: thin at both ends, fuller when it works.
  void _belly(
    Canvas canvas,
    Offset a,
    Offset b, {
    required double from,
    required double to,
    required double shift,
    required double width,
    required double effort,
  }) {
    final d = b - a;
    final len = d.distance;
    if (len < .01) return;
    final n = Offset(-d.dy, d.dx) / len;
    final p = a + d * from + n * shift;
    final q = a + d * to + n * shift;
    final m = Offset.lerp(p, q, .45)!;
    final w = width * (.86 + .34 * effort);
    canvas.drawPath(
      Path()
        ..moveTo(p.dx, p.dy)
        ..quadraticBezierTo((m + n * w * 2).dx, (m + n * w * 2).dy, q.dx, q.dy)
        ..quadraticBezierTo((m - n * w * 2).dx, (m - n * w * 2).dy, p.dx, p.dy),
      _glowPaint(effort),
    );
  }

  Paint _glowPaint(double effort) =>
      _fill(Color.lerp(style.near, style.glow, .3 + .7 * effort.clamp(0, 1))!);

  bool _works(Muscle m) => glow && clip.muscles.contains(m);

  void _side(Canvas canvas, Skeleton b, double effort, PropContext props) {
    final up = b.up;
    final upper =
        (b.shoulder - b.spine) / math.max(.01, (b.shoulder - b.spine).distance);
    final ahead = Offset(upper.dy, -upper.dx);

    // Far side.
    _drawBone(canvas, b.shoulderFar, b.elbowFar, 3.1, 2.6, style.far);
    _drawBone(canvas, b.elbowFar, b.handFar, 2.6, 1.8, style.far);
    canvas.drawCircle(b.handFar, 2.3, _fill(style.far));
    _drawBone(canvas, b.hipFar, b.kneeFar, 4.9, 3.6, style.far);
    _drawBone(canvas, b.kneeFar, b.ankleFar, 3.5, 2.2, style.far);
    _sideFoot(canvas, b.ankleFar, b.toeFar, style.far);

    // Head, neck, torso.
    final chest = b.shoulder - upper * 6.2 + ahead * .5;
    final torso = Path()
      ..fillType = PathFillType.nonZero
      ..addPath(_bone(b.hip, b.spine, 5.7, 5.2), Offset.zero)
      ..addPath(_bone(b.spine, chest, 5.2, 6.6), Offset.zero);
    _drawBone(canvas, b.shoulder - upper * 3, b.head, 3, 2.5, style.near);
    final body = _fill(style.near);
    _drawBone(canvas, b.hip, b.spine, 5.7, 5.2, style.near);
    _drawBone(canvas, b.spine, chest, 5.2, 6.6, style.near);
    _sideHead(canvas, b, props.phase);

    if (_works(Muscle.chest)) {
      _belly(
        canvas,
        b.shoulder - upper * 1.5,
        b.spine,
        from: .1,
        to: .78,
        shift: 3.9,
        width: 2.3,
        effort: effort,
      );
    }
    if (_works(Muscle.abs)) {
      _belly(
        canvas,
        b.spine + up * 3,
        b.hip,
        from: .02,
        to: .95,
        shift: 3.2,
        width: 1.7,
        effort: effort,
      );
    }
    if (_works(Muscle.obliques)) {
      _belly(
        canvas,
        b.spine + up * 3,
        b.hip,
        from: .05,
        to: .9,
        shift: .6,
        width: 1.8,
        effort: effort,
      );
    }
    if (_works(Muscle.lats)) {
      _belly(
        canvas,
        b.shoulder - upper * 3,
        b.hip,
        from: .04,
        to: .72,
        shift: -3.5,
        width: 2.1,
        effort: effort,
      );
    }
    if (_works(Muscle.lowerBack)) {
      _belly(
        canvas,
        b.spine + up * 2,
        b.hip,
        from: .02,
        to: .9,
        shift: -3.4,
        width: 1.6,
        effort: effort,
      );
    }
    if (_works(Muscle.traps)) {
      _belly(
        canvas,
        b.shoulder + upper * 2.6,
        b.spine,
        from: 0,
        to: .55,
        shift: -2.6,
        width: 1.6,
        effort: effort,
      );
    }

    // Near leg, with a line of shade where it crosses the body.
    canvas.save();
    canvas.clipPath(torso);
    final gap = _fill(style.gap);
    final d = b.knee - b.hipNear;
    final start = b.hipNear + d * .34;
    canvas.drawPath(_bone(start, b.knee, 4.6, 4.7), gap);
    canvas.restore();
    _drawBone(canvas, b.hipNear, b.knee, 5.4, 3.9, style.near);
    _drawBone(canvas, b.knee, b.ankle, 3.8, 2.4, style.near);
    _sideFoot(canvas, b.ankle, b.toe, style.near);
    if (_works(Muscle.glutes)) {
      final back = Offset(-up.dy, up.dx);
      canvas.drawCircle(
        b.hip + back * 2.2 - up * .8,
        3 + .6 * effort,
        _glowPaint(effort),
      );
    }
    if (_works(Muscle.quads)) {
      _belly(
        canvas,
        b.hipNear,
        b.knee,
        from: .1,
        to: .95,
        shift: 1.9,
        width: 2,
        effort: effort,
      );
    }
    if (_works(Muscle.hamstrings)) {
      _belly(
        canvas,
        b.hipNear,
        b.knee,
        from: .12,
        to: .95,
        shift: -1.9,
        width: 1.8,
        effort: effort,
      );
    }
    if (_works(Muscle.calves)) {
      _belly(
        canvas,
        b.knee,
        b.ankle,
        from: .05,
        to: .68,
        shift: -1.3,
        width: 1.7,
        effort: effort,
      );
    }

    for (final p in clip.middle) {
      p(canvas, props);
    }

    // Near arm.
    canvas.save();
    canvas.clipPath(
      Path()
        ..addPath(torso, Offset.zero)
        ..addPath(_bone(b.hipNear, b.knee, 5.4, 3.9), Offset.zero)
        ..addOval(Rect.fromCircle(center: b.head, radius: Bones.head)),
    );
    canvas.drawPath(
      _bone(Offset.lerp(b.shoulderNear, b.elbow, .12)!, b.elbow, 3.2, 3.8),
      gap,
    );
    canvas.drawPath(_bone(b.elbow, b.hand, 3.8, 3.2), gap);
    canvas.restore();
    _drawBone(canvas, b.shoulderNear, b.elbow, 3.4, 2.8, style.near);
    _drawBone(canvas, b.elbow, b.hand, 2.7, 2, style.near);
    canvas.drawCircle(b.hand, 2.5, body);
    if (_works(Muscle.shoulders)) {
      canvas.drawCircle(b.shoulderNear, 2.5 + .5 * effort, _glowPaint(effort));
    }
    if (_works(Muscle.biceps)) {
      _belly(
        canvas,
        b.shoulderNear,
        b.elbow,
        from: .2,
        to: .98,
        shift: .95,
        width: 1.35,
        effort: effort,
      );
    }
    if (_works(Muscle.triceps)) {
      _belly(
        canvas,
        b.shoulderNear,
        b.elbow,
        from: .15,
        to: .95,
        shift: -1,
        width: 1.35,
        effort: effort,
      );
    }
    if (_works(Muscle.forearms)) {
      _belly(
        canvas,
        b.elbow,
        b.hand,
        from: .05,
        to: .8,
        shift: 0,
        width: 1.15,
        effort: effort,
      );
    }
  }

  void _sideFoot(Canvas canvas, Offset ankle, double toe, Color color) {
    canvas.save();
    canvas.translate(ankle.dx, ankle.dy);
    // Heel lifts around the ball of the foot; toes lift around the heel.
    canvas.rotate(-toe * math.pi / 180);
    canvas.drawPath(
      Path()
        ..moveTo(-3.6, -1)
        ..quadraticBezierTo(-4.2, -4, -2.6, -4)
        ..lineTo(8.6, -4)
        ..quadraticBezierTo(10.6, -3.8, 9.4, -2)
        ..quadraticBezierTo(6.5, .2, 2.2, 1)
        ..close(),
      _fill(color),
    );
    canvas.restore();
  }

  void _sideHead(Canvas canvas, Skeleton b, double phase) {
    canvas.save();
    canvas.translate(b.head.dx, b.head.dy);
    canvas.rotate(-b.headAngle);
    const r = Bones.head;
    // Headband tails flutter behind.
    final wave = math.sin(phase * 4 * math.pi);
    final tail = Paint()
      ..color = style.band
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5;
    // They sink with gravity: back over the nape when the face points down, flat
    // on the mat when it points up.
    const knot = Offset(-r * .88, 2);
    final sink = math.sin(b.headAngle) * (b.headAngle < 0 ? 1.45 : .75);
    canvas.save();
    canvas.translate(knot.dx, knot.dy);
    canvas.rotate(sink);
    canvas.translate(-knot.dx, -knot.dy);
    for (final (dy, k) in const [(0.0, 1.0), (-1.6, .6)]) {
      canvas.drawPath(
        Path()
          ..moveTo(-r * .88, 2)
          ..quadraticBezierTo(
            -r - 2.4,
            2.4 + dy + wave * .7 * k,
            -r - 4.6,
            .6 + dy * 1.4 - wave * 1.1 * k,
          ),
        tail,
      );
    }
    canvas.restore();
    final head = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.drawPath(head, _fill(style.near));
    canvas.clipPath(head);
    canvas.save();
    canvas.rotate(.1);
    canvas.drawRect(
      const Rect.fromLTRB(-r - 1, 1, r + 1, 3.7),
      _fill(style.band),
    );
    canvas.restore();
    canvas.restore();
  }

  void _front(Canvas canvas, Skeleton b, double effort, PropContext props) {
    final body = _fill(style.near);
    final torso = Path()
      ..addOval(Rect.fromCircle(center: b.shoulderNear, radius: 3.9))
      ..addOval(Rect.fromCircle(center: b.shoulderFar, radius: 3.9))
      ..addOval(Rect.fromCircle(center: b.hipNear, radius: 5))
      ..addOval(Rect.fromCircle(center: b.hipFar, radius: 5));
    final across =
        (b.shoulderNear - b.shoulderFar) /
        math.max(.01, (b.shoulderNear - b.shoulderFar).distance);
    final mid = Offset.lerp(b.hip, b.shoulder, .42)!;
    final outline = Path()
      ..moveTo(
        (b.shoulderFar - across * 2.4).dx,
        (b.shoulderFar + b.up * 3.2).dy,
      )
      ..lineTo((b.shoulder - across * 2.6).dx, (b.shoulder + b.up * 1.6).dy)
      ..lineTo((b.shoulder + across * 2.6).dx, (b.shoulder + b.up * 1.6).dy)
      ..lineTo(
        (b.shoulderNear + across * 2.4).dx,
        (b.shoulderNear + b.up * 3.2).dy,
      )
      ..quadraticBezierTo(
        (b.shoulderNear + across * 2.6 - b.up * 9).dx,
        (b.shoulderNear + across * 2.6 - b.up * 9).dy,
        (mid + across * 7.4).dx,
        (mid + across * 7.4).dy,
      )
      ..quadraticBezierTo(
        (b.hipNear + across * 4.6 + b.up * 4).dx,
        (b.hipNear + across * 4.6 + b.up * 4).dy,
        (b.hipNear + across * 5).dx,
        (b.hipNear + across * 5).dy,
      )
      ..lineTo((b.hipFar - across * 5).dx, (b.hipFar - across * 5).dy)
      ..quadraticBezierTo(
        (b.hipFar - across * 4.6 + b.up * 4).dx,
        (b.hipFar - across * 4.6 + b.up * 4).dy,
        (mid - across * 7.4).dx,
        (mid - across * 7.4).dy,
      )
      ..quadraticBezierTo(
        (b.shoulderFar - across * 2.6 - b.up * 9).dx,
        (b.shoulderFar - across * 2.6 - b.up * 9).dy,
        (b.shoulderFar - across * 2.4).dx,
        (b.shoulderFar + b.up * 3.2).dy,
      )
      ..close();

    // Legs.
    for (final (hip, knee, ankle, sign) in [
      (b.hipFar, b.kneeFar, b.ankleFar, -1.0),
      (b.hipNear, b.knee, b.ankle, 1.0),
    ]) {
      _drawBone(canvas, hip, knee, 5, 3.8, style.near);
      _drawBone(canvas, knee, ankle, 3.6, 2.4, style.near);
      canvas.save();
      canvas.translate(ankle.dx, ankle.dy);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(-3.2 + sign * .8, -4, 3.2 + sign * 1.6, 0),
          const Radius.circular(2),
        ),
        body,
      );
      canvas.restore();
      if (_works(Muscle.quads)) {
        _belly(
          canvas,
          hip,
          knee,
          from: .12,
          to: .95,
          shift: 0,
          width: 2.3,
          effort: effort,
        );
      }
      if (_works(Muscle.glutes)) {
        canvas.drawCircle(hip, 3 + .5 * effort, _glowPaint(effort * .7));
      }
      if (_works(Muscle.calves)) {
        _belly(
          canvas,
          knee,
          ankle,
          from: .04,
          to: .66,
          shift: 0,
          width: 1.9,
          effort: effort,
        );
      }
    }

    _drawBone(canvas, b.shoulder - b.up * 1, b.head, 2.9, 2.6, style.near);
    canvas.drawPath(torso, body);
    canvas.drawPath(outline, body);

    Offset local(double x, double y) => b.hip + across * x + b.up * y;
    if (_works(Muscle.chest)) {
      for (final s in const [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: local(4.3 * s, 20.5),
            width: 7.2 + effort * .7,
            height: 5.2 + effort * .6,
          ),
          _glowPaint(effort),
        );
      }
    }
    if (_works(Muscle.abs)) {
      for (var i = 0; i < 3; i++) {
        for (final s in const [-1.0, 1.0]) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(
                center: local(1.9 * s, 14.6 - i * 4),
                width: 3.2,
                height: 3.2,
              ),
              const Radius.circular(1),
            ),
            _glowPaint(effort),
          );
        }
      }
    }
    if (_works(Muscle.obliques)) {
      for (final s in const [-1.0, 1.0]) {
        _belly(
          canvas,
          local(5.8 * s, 16),
          local(5 * s, 4),
          from: 0,
          to: 1,
          shift: 0,
          width: 1.2,
          effort: effort,
        );
      }
    }
    if (_works(Muscle.lats)) {
      for (final s in const [-1.0, 1.0]) {
        _belly(
          canvas,
          local(8.6 * s, 22),
          local(5.4 * s, 8),
          from: 0,
          to: 1,
          shift: 0,
          width: 1.9,
          effort: effort,
        );
      }
    }
    if (_works(Muscle.traps)) {
      for (final s in const [-1.0, 1.0]) {
        _belly(
          canvas,
          b.shoulder + b.up * 2.4,
          local(7.4 * s, 26),
          from: 0,
          to: 1,
          shift: 0,
          width: 1.1,
          effort: effort,
        );
      }
    }

    for (final p in clip.middle) {
      p(canvas, props);
    }

    // Arms.
    for (final (shoulder, elbow, hand, side) in [
      (b.shoulderFar, b.elbowFar, b.handFar, -1.0),
      (b.shoulderNear, b.elbow, b.hand, 1.0),
    ]) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..addPath(outline, Offset.zero)
          ..addOval(Rect.fromCircle(center: b.head, radius: Bones.head)),
      );
      canvas.drawPath(
        _bone(Offset.lerp(shoulder, elbow, .12)!, elbow, 3.2, 3.8),
        _fill(style.gap),
      );
      canvas.drawPath(_bone(elbow, hand, 3.6, 3.2), _fill(style.gap));
      canvas.restore();
      _drawBone(canvas, shoulder, elbow, 3.4, 2.8, style.near);
      _drawBone(canvas, elbow, hand, 2.7, 2, style.near);
      canvas.drawCircle(hand, 2.5, body);
      if (_works(Muscle.shoulders)) {
        canvas.drawCircle(shoulder, 2.9 + .5 * effort, _glowPaint(effort));
      }
      if (_works(Muscle.biceps)) {
        _belly(
          canvas,
          shoulder,
          elbow,
          from: .22,
          to: .98,
          shift: -.5 * side,
          width: 1.4,
          effort: effort,
        );
      }
      if (_works(Muscle.triceps)) {
        _belly(
          canvas,
          shoulder,
          elbow,
          from: .18,
          to: .95,
          shift: .8 * side,
          width: 1.3,
          effort: effort,
        );
      }
      if (_works(Muscle.forearms)) {
        _belly(
          canvas,
          elbow,
          hand,
          from: .05,
          to: .8,
          shift: 0,
          width: 1.1,
          effort: effort,
        );
      }
    }

    // Head.
    canvas.save();
    canvas.translate(b.head.dx, b.head.dy);
    canvas.rotate(-b.headAngle);
    const r = Bones.head;
    final head = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.drawPath(head, body);
    canvas.clipPath(head);
    canvas.drawRect(const Rect.fromLTRB(-r, 1, r, 3.7), _fill(style.band));
    canvas.restore();
  }

  @override
  bool shouldRepaint(FigurePainter old) =>
      old.clip != clip ||
      old.style != style ||
      old.phase != phase ||
      old.showTrack != showTrack ||
      old.glow != glow;
}
