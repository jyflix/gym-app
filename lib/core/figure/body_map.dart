import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../domain/muscle.dart';
import '../haptics.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';

/// The side of the athlete a [BodyMap] shows.
enum BodySide {
  front({
    Muscle.shoulders,
    Muscle.chest,
    Muscle.biceps,
    Muscle.abs,
    Muscle.obliques,
    Muscle.forearms,
    Muscle.quads,
    Muscle.calves,
  }),
  back({
    Muscle.traps,
    Muscle.shoulders,
    Muscle.lats,
    Muscle.triceps,
    Muscle.forearms,
    Muscle.lowerBack,
    Muscle.glutes,
    Muscle.hamstrings,
    Muscle.calves,
  });

  const BodySide(this.muscles);

  /// The muscles you can see from this side, from top to bottom.
  final Set<Muscle> muscles;
}

/// The athlete as a muscle map: which muscles worked, and how much.
///
/// Colour spreads through the muscles from top to bottom when they are first
/// seen, and again whenever their heat changes. Changing [side] makes the
/// athlete turn around.
class BodyMap extends StatefulWidget {
  const BodyMap({
    super.key,
    required this.heat,
    this.side = BodySide.front,
    this.height = 320,
    this.onFloor = false,
    this.selected,
    this.onTap,
    this.showHeadband = true,
  });

  /// How much each muscle was trained, from 0 (not at all) to 1 (a lot).
  /// Muscles that are left out count as 0.
  final Map<Muscle, double> heat;
  final BodySide side;

  /// The athlete is about 0.4 times as wide as tall, and shrinks to fit if
  /// there is less room.
  final double height;

  /// Colours for the dark floor, or for a page or card.
  final bool onFloor;

  /// Gets an outline and a soft pulse.
  final Muscle? selected;

  /// Turns every muscle into a button. Thumbs may miss by a little.
  final ValueChanged<Muscle>? onTap;
  final bool showHeadband;

  @override
  State<BodyMap> createState() => _BodyMapState();
}

/// The front and the back of the athlete next to each other.
class BodyMapPair extends StatelessWidget {
  const BodyMapPair({
    super.key,
    required this.heat,
    this.height = 320,
    this.onFloor = false,
    this.selected,
    this.onTap,
    this.showHeadband = true,
  });

  final Map<Muscle, double> heat;
  final double height;
  final bool onFloor;
  final Muscle? selected;
  final ValueChanged<Muscle>? onTap;
  final bool showHeadband;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    spacing: height * .05,
    children: [
      for (final side in BodySide.values)
        Flexible(
          child: BodyMap(
            heat: heat,
            side: side,
            height: height,
            onFloor: onFloor,
            selected: selected,
            onTap: onTap,
            showHeadband: showHeadband,
          ),
        ),
    ],
  );
}

class _BodyMapState extends State<BodyMap> with SingleTickerProviderStateMixin {
  late final _BodyMotion _motion = _BodyMotion(this, widget.side);
  bool _shown = false;
  Muscle? _pressed;

  /// How far a thumb may miss a muscle, in logical pixels.
  static const _reach = 16.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.still = Motion.reduced(context);
    if (_shown) return;
    _shown = true;
    _motion
      ..warm(widget.heat, after: .12)
      ..select(widget.selected);
  }

  @override
  void didUpdateWidget(BodyMap old) {
    super.didUpdateWidget(old);
    final turned = old.side != widget.side;
    if (turned) _motion.face(widget.side);
    // Muscles that come into view wait until they face us.
    _motion.warm(widget.heat, after: turned ? .24 : 0);
    if (old.selected != widget.selected) _motion.select(widget.selected);
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Muscle? _muscleAt(Offset position) {
    final stage = _Stage(context.size!);
    return _Anatomy.of(widget.side)
        .muscleAt(stage.toBody(position), _reach / stage.scale);
  }

  void _down(TapDownDetails details) {
    _pressed = _muscleAt(details.localPosition);
    if (_pressed case final muscle?) _motion.press(muscle);
  }

  void _up() {
    if (_pressed case final muscle?) _motion.release(muscle);
  }

  void _tap(Muscle muscle) {
    Haptics.fire(Haptic.select);
    _motion.contract(muscle);
    widget.onTap?.call(muscle);
  }

  @override
  Widget build(BuildContext context) {
    final tappable = widget.onTap != null;
    return Semantics(
      container: true,
      explicitChildNodes: tappable,
      image: !tappable,
      label: tappable
          ? _title(widget.side)
          : _summary(widget.side, widget.heat),
      child: GestureDetector(
        excludeFromSemantics: true,
        onTapDown: tappable ? _down : null,
        onTapUp: tappable ? (_) => _up() : null,
        onTapCancel: tappable ? _up : null,
        onTap: tappable
            ? () {
                if (_pressed case final muscle?) _tap(muscle);
              }
            : null,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(
              widget.height * _Stage.width / _Stage.height,
              widget.height,
            ),
            painter: _BodyPainter(
              motion: _motion,
              palette: context.k,
              onFloor: widget.onFloor,
              showHeadband: widget.showHeadband,
              side: widget.side,
              heat: widget.heat,
              selected: widget.selected,
              find: tappable ? _muscleAt : null,
              onTap: tappable ? _tap : null,
            ),
          ),
        ),
      ),
    );
  }
}

String _title(BodySide side) => switch (side) {
  BodySide.front => 'Muscle map, front',
  BodySide.back => 'Muscle map, back',
};

/// Heat in words, for screen readers.
String _describe(Muscle muscle, Map<Muscle, double> heat) {
  final amount = switch (heat[muscle] ?? 0) {
    <= 0 => 'not trained',
    < .34 => 'trained a little',
    < .67 => 'trained',
    _ => 'trained a lot',
  };
  return '${muscle.label}, $amount';
}

String _summary(BodySide side, Map<Muscle, double> heat) {
  final trained = [
    for (final m in side.muscles)
      if ((heat[m] ?? 0) > 0) _describe(m, heat),
  ];
  return [
    _title(side),
    if (trained.isEmpty) 'Nothing trained yet' else ...trained,
  ].join('. ');
}

/// Places the drawing in a widget: centred, as big as fits.
class _Stage {
  _Stage(this._size);

  /// Size of the drawing in its own units. The athlete is 200 tall; the rest is
  /// room for outlines.
  static const width = 84.0;
  static const height = 203.0;

  final Size _size;

  late final double scale = math.min(
    _size.width / width,
    _size.height / height,
  );

  /// The middle of the body, level with the top of the drawing.
  late final Offset origin = Offset(
    _size.width / 2,
    (_size.height - height * scale) / 2,
  );

  Offset toBody(Offset p) => (p - origin) / scale;

  Rect toWidget(Rect r) => Rect.fromPoints(
    r.topLeft * scale + origin,
    r.bottomRight * scale + origin,
  );
}

/// The few colours of the picture, for a page or for the dark floor.
class _BodyColors {
  _BodyColors(KPalette k, {required bool onFloor})
    : hot = onFloor ? k.floorAccent : k.accent,
      outline = onFloor ? k.onFloor : k.ink,
      _low = onFloor ? k.floorRaised : k.line,
      _high = onFloor ? k.onFloorMuted : k.muted,
      _dark = onFloor || k.isDark;

  /// A muscle that was trained a lot, and the headband.
  final Color hot;

  /// The line around the selected muscle.
  final Color outline;

  final Color _low;
  final Color _high;
  final bool _dark;

  late final Color body = Color.lerp(_low, _high, _dark ? .1 : 0)!;

  /// A muscle that was not trained.
  late final Color quiet = Color.lerp(_low, _high, _dark ? .3 : .24)!;

  /// The body where it turns away from the light.
  late final Color shade = Color.lerp(
    body,
    const Color(0xFF000000),
    _dark ? .3 : .1,
  )!;

  /// Starts at a clear step, so a little training is easy to tell from none.
  Color at(double heat) =>
      heat <= 0 ? quiet : Color.lerp(quiet, hot, .24 + .76 * heat)!;
}

/// A number on a spring. All springs of a body read the same clock, so one
/// ticker moves them all, and each keeps its speed when its target changes.
class _Spring {
  _Spring(this._value);

  double _value;
  Simulation? _run;
  double _start = 0;

  double at(double now) =>
      _run == null || now <= _start ? _value : _run!.x(now - _start);

  double speed(double now) =>
      _run == null || now <= _start ? 0 : _run!.dx(now - _start);

  void jump(double to) {
    _value = to;
    _run = null;
  }

  /// Heads for [to] after a pause. A [kick] adds speed.
  void aim(
    double to, {
    required double now,
    required Mass mass,
    double after = 0,
    double kick = 0,
  }) {
    _value = at(now);
    _run = SpringSimulation(
      mass.spring,
      _value,
      to,
      speed(now) + kick,
      snapToEnd: true,
      tolerance: const Tolerance(distance: .001, velocity: .01),
    );
    _start = now + after;
  }

  /// True once it has arrived. A finished run is put away.
  bool settle(double now) {
    final run = _run;
    if (run == null) return true;
    if (now <= _start || !run.isDone(now - _start)) return false;
    jump(run.x(now - _start));
    return true;
  }
}

/// New heat spreading over a muscle from its belly to its edges.
class _Wave {
  _Wave(this.heat, {required this.rise});

  final double heat;

  /// How much warmer it is than what it covers. A big jump pumps harder.
  final double rise;
  final spread = _Spring(0);
}

/// What one muscle is doing.
class _MuscleState {
  /// Heat below all waves.
  double base = 0;
  final List<_Wave> waves = [];

  /// 1 when fully contracted.
  final squeeze = _Spring(0);

  /// 1 when it wears the line of the selected muscle.
  final outline = _Spring(0);

  /// Where the heat is heading.
  double get heat => waves.isEmpty ? base : waves.last.heat;

  /// How much bigger the muscle is while blood rushes in.
  double swell(double now) => waves.fold(
    0,
    (sum, w) => sum + math.max(0, w.spread.speed(now)) * w.rise * .024,
  );

  bool settle(double now) {
    // A wave that has reached the edges hides everything below it.
    final top = waves.lastIndexWhere((w) => w.spread.at(now) >= 1);
    if (top >= 0) {
      base = waves[top].heat;
      waves.removeRange(0, top);
    }
    waves.removeWhere((w) => w.spread.settle(now));
    final calm = squeeze.settle(now);
    return outline.settle(now) && calm && waves.isEmpty;
  }
}

/// Everything that moves on one body, on one clock.
class _BodyMotion extends ChangeNotifier {
  _BodyMotion(TickerProvider vsync, this._side)
    : turn = _Spring(_side.index.toDouble()) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  double _origin = 0;

  /// Seconds.
  double now = 0;

  /// Jump to the end instead of moving.
  bool still = false;

  BodySide _side;

  /// Half turns: at 0 we see the front, at 1 the back.
  final _Spring turn;
  final Map<Muscle, _MuscleState> muscles = {
    for (final m in Muscle.values) m: _MuscleState(),
  };

  Muscle? _selected;
  double _selectedAt = 0;

  bool get _pulsing => !still && _side.muscles.contains(_selected);

  /// The pulse of the selected muscle, from 0 to 1 and over again.
  double pulse(Muscle muscle) =>
      _pulsing && muscle == _selected ? (now - _selectedAt) / 2.4 % 1 : 0;

  void _tick(Duration elapsed) {
    now = _origin + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    final calm = _settle();
    if (calm && !_pulsing) _ticker.stop();
  }

  /// Puts away what has arrived. True when nothing is left to move.
  bool _settle() {
    var calm = turn.settle(now);
    for (final m in muscles.values) {
      calm &= m.settle(now);
    }
    notifyListeners();
    return calm;
  }

  void _move(
    _Spring spring,
    double to,
    Mass mass, {
    double after = 0,
    double kick = 0,
  }) {
    if (still) {
      spring.jump(to);
      _settle();
      return;
    }
    spring.aim(to, now: now, mass: mass, after: after, kick: kick);
    if (!_ticker.isActive) {
      _origin = now;
      _ticker.start();
    }
  }

  void face(BodySide side) {
    _side = side;
    _move(turn, side.index.toDouble(), Mass.kg25);
  }

  /// Brings the muscles in view to [heat], one after another.
  void warm(Map<Muscle, double> heat, {double after = 0}) {
    for (final m in _side.muscles) {
      final muscle = muscles[m]!;
      final to = (heat[m] ?? 0).clamp(0.0, 1.0);
      if (to == muscle.heat) continue;
      final wave = _Wave(to, rise: math.max(0, to - muscle.heat));
      muscle.waves.add(wave);
      _move(wave.spread, 1, Mass.kg25, after: after);
      after += .065;
    }
  }

  void select(Muscle? muscle) {
    if (_selected case final old?) {
      _move(muscles[old]!.outline, 0, Mass.kg1);
    }
    _selected = muscle;
    _selectedAt = now;
    if (muscle != null) _move(muscles[muscle]!.outline, 1, Mass.kg5);
  }

  void press(Muscle muscle) => _squeeze(muscle, .7, Mass.kg1);

  void release(Muscle muscle) => _squeeze(muscle, 0, Mass.kg5);

  /// One hard squeeze, whether the thumb stayed down or only brushed by.
  void contract(Muscle muscle) {
    final slack = 1 - muscles[muscle]!.squeeze.at(now);
    _squeeze(muscle, 0, Mass.kg15, kick: 26 * slack);
  }

  void _squeeze(Muscle muscle, double to, Mass mass, {double kick = 0}) {
    if (!still) _move(muscles[muscle]!.squeeze, to, mass, kick: kick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

/// A round piece of the body. While the athlete turns, the piece keeps its
/// thickness and the muscles on it slide around it.
enum _Part {
  torso(_Drawing.torso, radius: 20, depth: .62),
  arm(_Drawing.arm, root: 8.1, slant: .268, radius: 8.9, taper: .048),
  leg(_Drawing.leg, root: 4.7, slant: .057, radius: 15.6, taper: .058),
  foot(_Drawing.foot, root: 4.7, slant: .057, depth: 2.1, ahead: 7);

  const _Part(
    this._points, {
    this.root = 0,
    this.slant = 0,
    this.radius = 0,
    this.taper = 0,
    this.depth = 1,
    this.ahead = 0,
  });

  factory _Part.of(Muscle muscle) => switch (muscle) {
    Muscle.shoulders ||
    Muscle.biceps ||
    Muscle.triceps ||
    Muscle.forearms => arm,
    Muscle.quads || Muscle.hamstrings || Muscle.calves => leg,
    _ => torso,
  };

  final String _points;

  /// Where its middle line crosses the top of the drawing, and how far that
  /// line moves sideways per unit down.
  final double root;
  final double slant;

  /// Half its thickness at the top of the drawing, and how much thinner it gets
  /// per unit down.
  final double radius;
  final double taper;

  /// Front to back, compared with side to side.
  final double depth;

  /// How far it sticks out in front of the body.
  final double ahead;

  static final Map<_Part, Path> _outlines = {
    for (final part in values)
      part: _soft([
        ..._read(part._points),
        if (part == torso) ..._mirrored(_read(part._points)),
      ]),
  };

  Path get outline => _outlines[this]!;

  double middleAt(double y) => root + slant * y;

  double radiusAt(double y) => radius - taper * y;
}

/// A closed shape on the right half of the picture, drawn around its own middle.
class _Shape {
  factory _Shape(_Part part, String points) {
    final path = _soft(_read(points));
    final middle = path.getBounds().center;
    return _Shape._(part, path.shift(-middle), middle);
  }

  _Shape._(this.part, this.path, this.middle);

  final _Part part;
  final Path path;
  final Offset middle;

  late final Rect bounds = path.getBounds().shift(middle);
  late final List<Offset> _rim = [
    for (final line in path.computeMetrics())
      for (var d = 0.0; d < line.length; d += 1.5)
        line.getTangentForOffset(d)!.position,
  ];

  /// How thick the body is here, and where across it the shape sits: -1 to 1.
  late final double radius = part.radiusAt(middle.dy);
  late final double across = ((middle.dx - part.middleAt(middle.dy)) / radius)
      .clamp(-.93, .93);

  /// The way the fibres run: along the longest side.
  late final double grain = () {
    var (xx, yy, xy) = (0.0, 0.0, 0.0);
    for (final p in _rim) {
      xx += p.dx * p.dx;
      yy += p.dy * p.dy;
      xy += p.dx * p.dy;
    }
    return math.atan2(2 * xy, xx - yy) / 2;
  }();

  /// 0 inside.
  double distanceTo(Offset p) {
    final local = p - middle;
    if (path.contains(local)) return 0;
    return _rim.map((q) => (q - local).distance).reduce(math.min);
  }
}

/// A muscle as it is drawn on one side of the body: its bellies, and the shape
/// that holds them all.
class _DrawnMuscle {
  _DrawnMuscle(this.name, String bellies, String? outline)
    : bellies = [
        for (final belly in bellies.split(' | ')) _Shape(_Part.of(name), belly),
      ],
      outline = _Shape(_Part.of(name), outline ?? bellies);

  final Muscle name;
  final List<_Shape> bellies;
  final _Shape outline;

  /// The outlines of both halves in one path, so a see-through line stays even
  /// where they meet.
  late final Path both = Path()
    ..addPath(outline.path, outline.middle)
    ..addPath(
      outline.path.transform(Matrix4.diagonal3Values(-1, 1, 1).storage),
      outline.middle.scale(-1, 1),
    );

  /// The space it takes up, left and right together.
  Rect get area {
    final Rect(:top, :right, :bottom) = outline.bounds;
    return Rect.fromLTRB(-right, top, right, bottom);
  }
}

/// The muscles of one side, ready to draw and to touch.
class _Anatomy {
  _Anatomy._(Map<Muscle, String> bellies, Map<Muscle, String> outlines)
    : muscles = [
        for (final MapEntry(key: name, :value) in bellies.entries)
          _DrawnMuscle(name, value, outlines[name]),
      ];

  static final _front = _Anatomy._(_Drawing.front, _Drawing.frontOutlines);
  static final _back = _Anatomy._(_Drawing.back, _Drawing.backOutlines);

  static _Anatomy of(BodySide side) => switch (side) {
    BodySide.front => _front,
    BodySide.back => _back,
  };

  final List<_DrawnMuscle> muscles;

  /// The muscle under [p], or else the nearest one within [reach].
  Muscle? muscleAt(Offset p, double reach) {
    final onRight = Offset(p.dx.abs(), p.dy);
    Muscle? nearest;
    for (final m in muscles) {
      final distance = m.outline.distanceTo(onRight);
      if (distance >= reach) continue;
      nearest = m.name;
      reach = distance;
    }
    return nearest;
  }
}

/// One side of the body at an angle. At 0 it faces us.
///
/// Everything is worked out for the right half. The left half does the same in
/// a mirror, where turning goes the other way.
class _View {
  _View(this.side, double angle) : sin = math.sin(angle), cos = math.cos(angle);

  final BodySide side;
  final double sin;
  final double cos;

  final _matrix = Matrix4.identity();

  /// Moves the canvas to a round piece of the body. Its outline comes closer to
  /// the middle as it turns, but never gets thin.
  void toPart(Canvas canvas, _Part part, int half) {
    final sin = this.sin * half;
    final across = part.depth * sin;
    final width = math.sqrt(cos * cos + across * across);
    final ahead = side == BodySide.front ? part.ahead : -part.ahead;
    canvas.scale(half.toDouble(), 1);
    _skew(
      canvas,
      width,
      part.slant * (cos - width),
      part.root * (cos - width) + ahead * sin,
    );
  }

  /// Moves the canvas to the middle of a shape: further around its piece of the
  /// body, and narrower towards the edge. False if it is out of sight.
  bool toShape(Canvas canvas, _Shape shape, int half) {
    final _Shape(:part, :across, :radius, middle: Offset(dy: y)) = shape;
    final sin = part.depth * this.sin * half;
    final rise = math.sqrt(1 - across * across);
    final width = cos - across / rise * sin;
    if (width < .02) return false;
    canvas.scale(half.toDouble(), 1);
    canvas.translate(0, y);
    _skew(
      canvas,
      width,
      part.slant * (cos - width),
      part.middleAt(y) * cos + radius * (across * cos + rise * sin),
    );
    return true;
  }

  void _skew(Canvas canvas, double width, double lean, double dx) {
    _matrix
      ..setEntry(0, 0, width)
      ..setEntry(0, 1, lean)
      ..setEntry(0, 3, dx);
    canvas.transform(_matrix.storage);
  }
}

class _BodyPainter extends CustomPainter {
  _BodyPainter({
    required this.motion,
    required this.palette,
    required this.onFloor,
    required this.showHeadband,
    required this.side,
    required this.heat,
    required this.selected,
    required this.find,
    required this.onTap,
  }) : super(repaint: motion);

  final _BodyMotion motion;
  final KPalette palette;
  final bool onFloor;
  final bool showHeadband;

  // For touch and screen readers. The picture follows [motion].
  final BodySide side;
  final Map<Muscle, double> heat;
  final Muscle? selected;
  final Muscle? Function(Offset position)? find;
  final ValueChanged<Muscle>? onTap;

  static final _head = Path()..addOval(_Drawing.head);
  static final _band = Path.combine(
    PathOperation.intersect,
    _head,
    Path()..addRect(_Drawing.band),
  );

  late final colors = _BodyColors(palette, onFloor: onFloor);
  final _fill = Paint();
  final _stroke = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final stage = _Stage(size);
    canvas.save();
    canvas.translate(stage.origin.dx, stage.origin.dy);
    canvas.scale(stage.scale);

    final angle = motion.turn.at(motion.now) * math.pi;
    final front = _View(BodySide.front, angle);
    final back = _View(BodySide.back, angle - math.pi);
    final (facing, hidden) = front.cos >= 0 ? (front, back) : (back, front);
    // The half of the picture that turns away from us, and how far it has.
    final far = facing.sin >= 0 ? 1 : -1;
    final depth = const Interval(
      .12,
      .5,
      curve: Curves.easeInOut,
    ).transform(facing.sin.abs());

    if (showHeadband && facing == front) _tails(canvas, angle);
    _limbs(canvas, facing, far, Color.lerp(colors.body, colors.shade, depth)!);
    _fill.color = colors.body;
    _part(canvas, facing, _Part.torso, 1, _fill);
    canvas.drawPath(_head, _fill);
    _limbs(canvas, facing, -far, colors.body);
    if (showHeadband) {
      canvas.drawPath(_band, _fill..color = colors.hot);
      if (facing == back) _tails(canvas, angle);
    }

    // Muscles, from far to near. During the turn those of the other side come
    // around the edges, with left and right swapped. Muscles on the far limbs
    // fade before the body gets in front of them.
    final views = [(facing, 1), if (depth > 0) (hidden, -1)];
    for (final (view, flip) in views) {
      _muscles(canvas, view, far * flip, 1 - depth, onLimbs: true);
    }
    for (final (view, _) in views) {
      _muscles(canvas, view, 1, 1, onLimbs: false);
      _muscles(canvas, view, -1, 1, onLimbs: false);
    }
    if (depth > 0) _nearArm(canvas, facing, -far, depth);
    for (final (view, flip) in views) {
      _muscles(canvas, view, -far * flip, 1, onLimbs: true);
    }
    if (depth < 1) _selection(canvas, facing, 1 - depth, 1 / stage.scale);
    canvas.restore();
  }

  void _part(Canvas canvas, _View view, _Part part, int half, Paint paint) {
    canvas.save();
    view.toPart(canvas, part, half);
    canvas.drawPath(part.outline, paint);
    canvas.restore();
  }

  void _limbs(Canvas canvas, _View view, int half, Color color) {
    _fill.color = color;
    for (final part in const [_Part.arm, _Part.leg, _Part.foot]) {
      _part(canvas, view, part, half, _fill);
    }
  }

  /// The arm on our side passes in front of the torso, with a thin shadow.
  void _nearArm(Canvas canvas, _View view, int half, double opacity) {
    _stroke
      ..strokeWidth = 1.6
      ..color = colors.shade.withValues(alpha: opacity);
    _part(canvas, view, _Part.arm, half, _stroke);
    _fill.color = colors.body.withValues(alpha: opacity);
    _part(canvas, view, _Part.arm, half, _fill);
  }

  void _muscles(
    Canvas canvas,
    _View view,
    int half,
    double opacity, {
    required bool onLimbs,
  }) {
    if (opacity <= 0) return;
    for (final muscle in _Anatomy.of(view.side).muscles) {
      if (onLimbs == (muscle.outline.part != _Part.torso)) {
        _muscle(canvas, view, muscle, half, opacity);
      }
    }
  }

  void _muscle(
    Canvas canvas,
    _View view,
    _DrawnMuscle muscle,
    int half,
    double opacity,
  ) {
    final now = motion.now;
    final state = motion.muscles[muscle.name]!;
    final size = 1 + state.swell(now);
    for (final belly in muscle.bellies) {
      _on(canvas, view, state, belly, half, () {
        canvas.scale(size);
        _fill.color = colors.at(state.base).withValues(alpha: opacity);
        canvas.drawPath(belly.path, _fill);
        for (final wave in state.waves) {
          final spread = wave.spread.at(now);
          if (spread <= 0) continue;
          canvas.save();
          canvas.scale(spread);
          _fill.color = colors.at(wave.heat).withValues(alpha: opacity);
          canvas.drawPath(belly.path, _fill);
          canvas.restore();
        }
      });
    }
  }

  /// Draws on a shape where it is right now: turned with the body, and squeezed
  /// shorter along its fibres and thicker across.
  void _on(
    Canvas canvas,
    _View view,
    _MuscleState state,
    _Shape shape,
    int half,
    VoidCallback draw,
  ) {
    canvas.save();
    if (view.toShape(canvas, shape, half)) {
      final squeeze = state.squeeze.at(motion.now);
      if (squeeze != 0) {
        canvas.rotate(shape.grain);
        canvas.scale(1 - .18 * squeeze, 1 + .13 * squeeze);
        canvas.rotate(-shape.grain);
      }
      draw();
    }
    canvas.restore();
  }

  /// A clean line around the selected muscle, with a soft pulse running off it.
  /// [px] is the size of a logical pixel.
  void _selection(Canvas canvas, _View view, double opacity, double px) {
    for (final muscle in _Anatomy.of(view.side).muscles) {
      final state = motion.muscles[muscle.name]!;
      final on = state.outline.at(motion.now);
      if (on < .01) continue;

      final path = muscle.outline.path;
      void trace(double width, Color color, {bool fill = false}) {
        _stroke
          ..strokeWidth = width * px * on
          ..color = color;
        for (final half in const [1, -1]) {
          _on(canvas, view, state, muscle.outline, half, () {
            canvas.drawPath(path, _stroke);
            if (fill) canvas.drawPath(path, _fill..color = color);
          });
        }
      }

      final pulse = motion.pulse(muscle.name);
      if (pulse > 0) {
        _stroke
          ..strokeWidth = (8 + 16 * Curves.easeOut.transform(pulse)) * px * on
          ..color = colors.hot.withValues(alpha: .34 * (1 - pulse) * opacity);
        canvas.drawPath(muscle.both, _stroke);
      }
      trace(8, colors.outline.withValues(alpha: opacity));
      trace(3.6, colors.body, fill: true);
      _muscle(canvas, view, muscle, 1, 1);
      _muscle(canvas, view, muscle, -1, 1);
    }
  }

  /// The loose ends of the headband. They trail behind when the head turns.
  void _tails(Canvas canvas, double angle) {
    final lag = (motion.turn.speed(motion.now) * .22).clamp(-.8, .8);
    Offset around(double distance, double turn, double y) => Offset(
      _Drawing.head.width / 2 * distance * math.sin(angle + math.pi + turn),
      _Drawing.band.center.dy + y,
    );
    final knot = around(1, 0, 0);
    _stroke
      ..strokeWidth = 2.9
      ..color = colors.hot;
    for (final (side, length) in const [(-1, 9.5), (1, 7.5)]) {
      final bend = around(1.16, side * .1 - lag * .4, 2);
      final end = around(1.3, side * .24 - lag, length);
      canvas.drawPath(
        Path()
          ..moveTo(knot.dx, knot.dy)
          ..quadraticBezierTo(bend.dx, bend.dy, end.dx, end.dy),
        _stroke,
      );
    }
  }

  @override
  bool? hitTest(Offset position) => switch (find) {
    final find? => find(position) != null,
    null => null,
  };

  @override
  SemanticsBuilderCallback? get semanticsBuilder {
    final onTap = this.onTap;
    if (onTap == null) return null;
    return (size) {
      final stage = _Stage(size);
      final order = side.muscles.toList();
      // Later ones lie on top: inner muscles over the wide reach of the arms.
      final muscles = [..._Anatomy.of(side).muscles]
        ..sort((a, b) => b.area.right.compareTo(a.area.right));
      return [
        for (final m in muscles)
          CustomPainterSemantics(
            key: ValueKey(m.name),
            rect: stage.toWidget(m.area),
            properties: SemanticsProperties(
              label: _describe(m.name, heat),
              textDirection: TextDirection.ltr,
              sortKey: OrdinalSortKey(order.indexOf(m.name).toDouble()),
              button: true,
              selected: m.name == selected,
              onTap: () => onTap(m.name),
            ),
          ),
      ];
    };
  }

  @override
  bool shouldRebuildSemantics(_BodyPainter old) =>
      old.side != side ||
      old.selected != selected ||
      (old.onTap == null) != (onTap == null) ||
      !mapEquals(old.heat, heat);

  @override
  bool shouldRepaint(_BodyPainter old) =>
      old.palette != palette ||
      old.onFloor != onFloor ||
      old.showHeadband != showHeadband;
}

List<Offset> _read(String points) => [
  for (final pair in points.split(' '))
    if (pair.split(',') case [final x, final y])
      Offset(double.parse(x), double.parse(y)),
];

/// The way back up the left side, for a line that runs down the right side.
List<Offset> _mirrored(List<Offset> right) => [
  for (final p in right.reversed)
    if (p.dx > 0) Offset(-p.dx, p.dy),
];

/// A soft closed curve through [points]: a centripetal Catmull-Rom spline, which
/// never loops or overshoots between uneven points.
Path _soft(List<Offset> points) {
  final n = points.length;
  final path = Path()..moveTo(points.first.dx, points.first.dy);
  for (var i = 0; i < n; i++) {
    final p0 = points[(i - 1 + n) % n];
    final p1 = points[i];
    final p2 = points[(i + 1) % n];
    final p3 = points[(i + 2) % n];
    final a = math.sqrt((p1 - p0).distance);
    final b = math.sqrt((p2 - p1).distance);
    final c = math.sqrt((p3 - p2).distance);
    final out =
        (p2 * (a * a) - p0 * (b * b) + p1 * (2 * a * a + 3 * a * b + b * b)) /
        (3 * a * (a + b));
    final into =
        (p1 * (c * c) - p3 * (b * b) + p2 * (2 * c * c + 3 * c * b + b * b)) /
        (3 * c * (c + b));
    path.cubicTo(out.dx, out.dy, into.dx, into.dy, p2.dx, p2.dy);
  }
  return path..close();
}

/// The athlete, 200 units tall, with the middle of the body at x = 0.
///
/// Only the right half is here; the left half is its mirror image. Every shape
/// is a soft closed curve through the listed `x,y` points, and `|` separates the
/// bellies of a muscle.
abstract final class _Drawing {
  static final head = Rect.fromCircle(
    center: const Offset(0, 14.2),
    radius: 12.2,
  );
  static const band = Rect.fromLTRB(-20, 7, 20, 12.2);

  /// Only its right edge, from the neck down to the middle.
  static const torso =
      '0,18.6 4.8,18 5.4,24.6 6.1,29.7 8.2,33.2 12.6,35.9 18.1,37.8 21.4,39 '
      '24,40.7 24,46 22.6,56 22.6,66 23.2,70.6 21.3,69.1 19.3,68 17.6,68.8 '
      '16.8,71 15.7,76 14.9,82 15.6,89 18,96.8 19.6,103 19.4,109 15.6,114.2 '
      '9.2,116.6 4.4,117 2.5,115 1.3,113.6 0,113.1';

  static const arm =
      '18,38.4 21.4,39 24.2,40.6 26.3,43.2 27.6,47.6 30.1,58.3 31.6,66.4 '
      '33.2,74.4 35.3,82 37.4,98.5 39.6,102.3 39.3,107.4 36.2,110 33.3,108.6 '
      '31.9,104.4 32.1,100 25.8,85.1 22.9,75 20.3,67 16.6,55.6 14,47 14.6,41';

  static const leg =
      '9.5,89 14.8,90 17,94.2 18.9,100.1 21,109.3 21.8,119.6 21.2,129.9 '
      '19.8,139.6 19.1,147.2 20.3,155.3 20.9,163 19.6,174 18.7,182.6 '
      '19.5,189.2 21.4,193.9 22.2,196.6 20.8,199.2 16.9,199.5 13,199.2 '
      '11.8,196.4 12.5,190.8 12.3,184.6 10.7,175.5 8.6,164 8.1,156 8.7,147 '
      '7.5,138.4 5.5,127.6 3.1,116.6 1,106.4 1.4,98.2 3.8,91.5';

  static const foot =
      '15.4,191.4 19,192 21.4,194.6 22,197.2 20.4,199.1 16.9,199.4 13.4,199 '
      '12.2,197 12.6,193.4';

  static const front = {
    Muscle.shoulders:
        '16.5,38.6 24.3,42.2 27,50 28.2,55.1 28.9,59.8 27.1,61 25.9,60.6 '
        '16.1,50.1 15.3,49 14.1,45.4 14.6,39.9 15.6,38.8',
    Muscle.chest:
        '10.5,42 12.4,43.4 13.2,47.2 14.6,50.3 18.9,55.7 18.5,58.2 11.8,62 '
        '5.4,61.2 1.8,57.9 0.8,56.5 0.6,52.9 0.6,49 0.8,45.3 2,43.7 4.4,43.1',
    Muscle.biceps:
        '21.2,58.4 26,62.1 29.3,62.4 30.5,67.1 31.2,71.3 29.2,76.2 26.5,75.6 '
        '23.7,72.6 23.1,71.6 21,65.4 19.5,59.4',
    Muscle.forearms:
        '31.9,76.2 32.6,76.8 34.2,82.7 35.4,94.1 35.7,98.4 34.1,98.8 '
        '32.7,97.8 32,96 27.9,87.2 26.3,82.9 25.5,79.1 27.1,77.7 29.4,77.5 '
        '31,76.4',
    Muscle.abs:
        '2.4,61.1 5,62.4 7.3,63.5 7.5,69.6 6.7,70.4 3.8,70.6 1.5,70.4 '
        '0.7,69.2 0.6,67.1 0.6,65.2 0.9,61.9 | 3.3,71.9 7.2,72.3 7.7,76 '
        '7.1,79.8 3.4,80.3 1.5,80.1 0.7,79 0.6,77.3 0.6,75 0.7,73.2 1.4,72.1 '
        '| 3.7,81.5 7,82.1 7.3,86.4 6,94 4.5,99.1 3.9,100.8 2.8,101.6 1,101 '
        '0.6,97.3 0.6,96.2 0.6,83.5 0.6,83.4 1.3,81.9',
    Muscle.obliques:
        '15.9,62.2 17.4,63.8 16.8,66.8 13.8,80.6 14.4,89 15.6,93.6 15.2,94.5 '
        '9.8,98.8 8.6,99.4 6.6,98.2 7.8,91.9 8.7,84.7 8.7,80.9 9,75.9 '
        '8.8,70.8 9,68.1 9.2,64.6 10.1,63.6 12.7,63.1',
    Muscle.quads:
        '16.8,100.3 17.8,100.4 18.3,102.3 19.9,109.6 20.6,122.7 18.8,138.5 '
        '18.1,142.1 17,141.9 16.7,140.6 15.1,124.4 16.1,103.4 | 7.2,118.6 '
        '9.4,124.6 14.6,142.5 13,147.3 10.3,148.4 9.6,143.9 7.1,129.6 '
        '5.5,121.6 5.7,120.5 6.2,118.8 | 12.5,99.5 14.8,101.3 14.6,105.4 '
        '13.8,119 14,128 13.9,129.4 12.7,129.6 11.8,127.5 10.5,124 8.7,118.4 '
        '8,117.6 7.1,117 7.1,105.7 9.8,100.4',
    Muscle.calves:
        '10.6,150.7 12.9,156.3 13.9,167.4 13.5,176.8 12.4,177 11.7,174.5 '
        '9.4,160.7 9.5,152.1 9.7,151.1 | 17.6,152.3 18.6,152.5 18.9,153.7 '
        '19.7,162.7 18.1,176.5 18,177.4 16.8,177.7 16,172 16.4,157.3',
  };

  static const frontOutlines = {
    Muscle.abs:
        '2,61.1 6,62.8 7.4,63.6 7.7,70.2 6.8,90 3.3,101.3 1.8,101.5 0.7,100.4 '
        '0.6,98.9 0.7,63.7 0.7,62.4',
    Muscle.quads:
        '12.4,99.3 17.3,100.1 19.3,106.4 20.6,118 20.2,130 18.5,141 '
        '17.5,142.9 13.4,147.1 10.4,148.6 9.3,143 7.5,133 5.4,122.2 5.8,118.4 '
        '6.5,112 7.3,104.6 9.3,100.7',
    Muscle.calves:
        '10,150.8 10.9,150.9 17.4,152.3 18.3,152.3 19.7,162.2 18.3,174.7 '
        '17.7,177.7 15.4,177.4 12.3,176.9 12,176 9.3,159.2',
  };

  static const back = {
    Muscle.traps:
        '1.4,26.6 3.9,26.8 5.3,30.9 7.6,34.2 12.7,37.2 18,39.2 18.6,40.5 '
        '17.1,43.1 11.2,47.9 4.3,62.9 4,63.7 3.1,64.5 1.5,64.4 0.6,62.9 '
        '0.6,62.6 0.6,28.4 0.6,28.2',
    Muscle.shoulders:
        '21.9,40.5 24.6,42.7 25.4,44.1 28.2,55.1 28.7,57.9 28,59.1 26.4,59.5 '
        '19,53.8 15.7,51.5 15.1,46.6 17.9,44.2 20.5,40.7',
    Muscle.lats:
        '11.6,50.8 13.5,50.9 15.5,53.1 19.2,55.9 18.1,61.6 13.9,76.9 '
        '10.7,83.1 7.9,86.8 6.1,87.2 1.1,83 0.7,82.2 0.6,80.5 0.6,73.5 '
        '0.6,71.5 1.1,66.7 3.8,65.5 4.7,64.9 5.2,64 10.6,51.4',
    Muscle.lowerBack:
        '11.1,85 13.4,85.2 14.4,88.9 14.6,91.8 9.5,94.7 3.2,98.6 2,98.8 '
        '0.8,97.6 0.6,94.5 0.6,91.6 0.9,87.8 2.4,86.8 6.2,88.5 9.2,87.5',
    Muscle.glutes:
        '13.1,94.6 16,95.6 18.4,102.7 19.6,108.1 19.8,112.6 12.8,118.1 '
        '6.2,116.9 0.9,108.2 0.7,107.6 0.6,105.6 0.9,102 2.3,100.4 3.7,99.8',
    Muscle.triceps:
        '21.2,57.7 22.9,58.7 23.4,59.5 26.5,71.7 26.1,77 24.8,77 24.2,75.3 '
        '20.8,64.7 19.6,60.9 19.9,60.1 20.5,58.1 | 29,60.5 30.3,65.8 '
        '31.6,72.6 31.9,74.4 31.1,75.1 29.5,74.7 27.7,70.5 26.7,66 25.7,61.2 '
        '27.5,60.7',
    Muscle.forearms:
        '32,76.3 33.6,79.7 34.9,88.3 35.6,95.8 35.9,97.8 35.3,98.7 33.3,98.4 '
        '31.6,95 27.3,85.7 25.5,79 26.7,78.1 27.5,77.5 29.5,76.9',
    Muscle.hamstrings:
        '5.9,118.5 8.6,119.3 10.9,119.9 11.4,122.7 12.6,133.4 13.2,145.4 '
        '13,149.4 10.3,149.3 9.7,144.4 6.2,125.1 5.1,119.2 | 18.9,115.9 '
        '20.1,116 20.5,116.7 20.4,126.1 18,144.5 17.6,149 15,149.5 14.5,145 '
        '13.9,133.3 12.5,120.4 12.7,119.6 13.6,119.2 17.3,117.2',
    Muscle.calves:
        '10,151 11.8,151 13.3,151.1 14,152.5 14,166.9 12.9,171.4 11.7,171.7 '
        '11,170.9 10.7,169.5 9.6,162.7 9.3,154.7 | 17.7,150.6 18.4,151.4 '
        '19.7,161.9 19.5,166.5 18.7,169.7 16.8,170.5 15.5,166.2 15.5,164 '
        '15.6,155.4 15.6,151.5 | 15,171.3 16.7,171.7 18.2,172.3 18.5,173.4 '
        '17.6,180.3 17.5,183.7 16.8,184.8 14.7,185 12,176.2 11.9,173.5 '
        '13.2,172.7',
  };

  static const backOutlines = {
    Muscle.triceps:
        '21,57.8 24.9,59.9 29.3,60.8 29.6,62.1 31.7,73.2 31.8,74.6 28,75.8 '
        '25.2,77.2 23,71.3 19.7,61.1 19.8,60.2',
    Muscle.hamstrings:
        '20,115.9 17.9,146.1 17.7,149 10,149.1 9.9,146.4 6,124.2 5,119.9 '
        '5.3,118.8 10.7,118.6 16.3,117.2',
    Muscle.calves:
        '12.6,151 18.2,151 18.7,152.9 19.7,161.9 17.7,179.4 17.1,184.5 '
        '14.7,185 11.6,174 9.4,159.5 10,151.1',
  };
}
