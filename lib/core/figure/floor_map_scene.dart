import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../../domain/zone.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/plates.dart';

/// The camera. World units are about a metre: x runs to the lower right of the
/// picture, y to the lower left, z up. One unit along the floor is one unit
/// across the picture.
abstract final class Iso {
  /// How much one unit of height shows, compared with one unit across.
  static const rise = 1.2;

  static Offset at(double x, double y, [double z = 0]) =>
      Offset(x - y, (x + y) / 2 - z * rise);

  /// The point of the floor at height [z] that is seen at [p].
  static Offset floor(Offset p, [double z = 0]) {
    final sum = (p.dy + z * rise) * 2;
    return Offset((sum + p.dx) / 2, (sum - p.dx) / 2);
  }
}

/// A point in the world.
typedef Spatial = (double x, double y, double z);

/// Where everything stands.
abstract final class ClubPlan {
  static const width = 21.2;
  static const depth = 16.6;
  static const wall = .3;
  static const wallHeight = 1.9;
  static const slab = .75;

  /// Height of a zone's floor above the corridors.
  static const tile = .2;

  /// The way in: the doorstep, the lobby, and past the entry gate.
  static const door = Offset(width, 12.9);
  static const outside = Offset(width + 1, 12.9);
  static const lobby = Offset(20.2, 12.9);
  static const gate = Offset(20.18, 11.2);

  static const areas = {
    Zone.lockers: Rect.fromLTRB(.7, .7, 6.1, 4.5),
    Zone.studio: Rect.fromLTRB(.7, 5.4, 6.1, 11.2),
    Zone.recovery: Rect.fromLTRB(.7, 12.1, 6.1, 16.1),
    Zone.cardio: Rect.fromLTRB(7.1, .7, 20.7, 5.1),
    Zone.strength: Rect.fromLTRB(7.1, 6.1, 14.2, 10.5),
    Zone.machines: Rect.fromLTRB(15.1, 6.1, 20.7, 10.5),
    Zone.platforms: Rect.fromLTRB(7.1, 11.5, 15.5, 16.1),
    Zone.frontDesk: Rect.fromLTRB(16.4, 11.5, 20.7, 16.1),
  };

  /// The zone at a point of the floor. Null in the corridors.
  static Zone? zoneAt(Offset p) {
    for (final MapEntry(key: zone, value: area) in areas.entries) {
      if (area.contains(p)) return zone;
    }
    return null;
  }
}

/// The materials of the model for one palette.
@immutable
class MapTones {
  const MapTones({
    required this.ground,
    required this.shade,
    required this.sides,
    required this.slab,
    required this.wall,
    required this.glass,
    required this.rubber,
    required this.carpet,
    required this.vinyl,
    required this.tile,
    required this.coolTile,
    required this.terrazzo,
    required this.oak,
    required this.maple,
    required this.cedar,
    required this.steel,
    required this.frame,
    required this.locker,
    required this.pad,
    required this.water,
    required this.leaf,
    required this.chalk,
    required this.chalkShade,
    required this.accent,
    required this.band,
    required this.shadow,
    required this.pit,
  });

  factory MapTones.of(
    Plate plate,
    Brightness brightness, {
    required bool onFloor,
  }) {
    final k = KPalette.of(plate, brightness);
    final night = onFloor || k.isDark;
    final mono = plate == Plate.white;
    final accent = mono
        ? (night ? const Color(0xFF9AA3AE) : const Color(0xFF2B3037))
        : plate.fill;
    return night
        ? MapTones(
            ground: onFloor ? k.floor : k.surface,
            shade: const Color(0xFF05070A),
            sides: (.16, .32),
            slab: const Color(0xFF3C434C),
            wall: const Color(0xFF626C78),
            glass: const Color(0xFF9FB4C6),
            rubber: const Color(0xFF262A30),
            carpet: const Color(0xFF2F353D),
            vinyl: const Color(0xFF2B3138),
            tile: const Color(0xFF4B545F),
            coolTile: const Color(0xFF45606B),
            terrazzo: const Color(0xFF4F5762),
            oak: const Color(0xFFAB8051),
            maple: const Color(0xFFAB8D69),
            cedar: const Color(0xFF8A5F3C),
            steel: const Color(0xFFB9C1CA),
            frame: const Color(0xFF7C8692),
            locker: const Color(0xFF87919D),
            pad: const Color(0xFF4A525C),
            water: const Color(0xFF7FB6C9),
            leaf: const Color(0xFF4F8A64),
            chalk: const Color(0xFFF4F6F7),
            chalkShade: const Color(0xFFBEC7D1),
            accent: accent,
            band: mono ? const Color(0xFF69727D) : plate.fill,
            shadow: const Color(0x4D000000),
            pit: const Color(0xFF1B1F24),
          )
        : MapTones(
            ground: k.surface,
            shade: const Color(0xFF27313D),
            sides: (.1, .24),
            slab: const Color(0xFFCDD3DA),
            wall: const Color(0xFFF1F3F6),
            glass: const Color(0xFFBCD2E0),
            rubber: const Color(0xFF6B747F),
            carpet: const Color(0xFF7E8792),
            vinyl: const Color(0xFF747D88),
            tile: const Color(0xFFB0B9C3),
            coolTile: const Color(0xFF9DB6C0),
            terrazzo: const Color(0xFFB5BEC7),
            oak: const Color(0xFFD2A671),
            maple: const Color(0xFFDDBF97),
            cedar: const Color(0xFFB98255),
            steel: const Color(0xFFE6EAEE),
            frame: const Color(0xFF414A55),
            locker: const Color(0xFFDDE2E7),
            pad: const Color(0xFF2E343C),
            water: const Color(0xFF9CCFDF),
            leaf: const Color(0xFF4E9A6B),
            chalk: const Color(0xFFFFFFFF),
            chalkShade: const Color(0xFFC3CCD6),
            accent: accent,
            band: mono ? const Color(0xFF69727D) : plate.fill,
            shadow: const Color(0x3027313D),
            pit: const Color(0xFF949EA9),
          );
  }

  /// What the model stands on. Dimmed zones fade toward it.
  final Color ground;

  /// Colour of shade, and how much of it lies on left and right sides. The
  /// light comes from the upper left, so tops have none.
  final Color shade;
  final (double left, double right) sides;
  final Color slab;
  final Color wall;
  final Color glass;

  /// Floors.
  final Color rubber;
  final Color carpet;
  final Color vinyl;
  final Color tile;
  final Color coolTile;
  final Color terrazzo;
  final Color oak;
  final Color maple;

  /// Equipment.
  final Color cedar;
  final Color steel;
  final Color frame;
  final Color locker;
  final Color pad;
  final Color water;
  final Color leaf;

  /// People.
  final Color chalk;
  final Color chalkShade;
  final Color accent;
  final Color band;
  final Color shadow;

  /// The floor under a lifted zone.
  final Color pit;

  Color left(Color c) => Color.lerp(c, shade, sides.$1)!;
  Color right(Color c) => Color.lerp(c, shade, sides.$2)!;
  Color deep(Color c, double by) => Color.lerp(c, shade, by)!;
  Color bright(Color c, double by) => Color.lerp(c, _white, by)!;

  /// [c] as it looks in a zone that is not selected.
  Color faded(Color c, double dim) =>
      dim <= 0 ? c : Color.lerp(c, ground.withValues(alpha: c.a), dim * .66)!;
}

const _white = Color(0xFFFFFFFF);

/// A box in the world. Boxes that don't overlap can always be put in order.
class const Block(
  final double x0,
  final double y0,
  final double z0,
  final double x1,
  final double y1,
  final double z1,
) {
  static const _slack = .001;

  Block union(Block o) => Block(
    math.min(x0, o.x0),
    math.min(y0, o.y0),
    math.min(z0, o.z0),
    math.max(x1, o.x1),
    math.max(y1, o.y1),
    math.max(z1, o.z1),
  );

  /// Whether this is on the far side of [o], or under it.
  bool isBehind(Block o) =>
      x1 <= o.x0 + _slack || y1 <= o.y0 + _slack || z1 <= o.z0 + _slack;

  /// Whether the two cover each other in the picture.
  bool meets(Block o) =>
      x0 - y1 < o.x1 - o.y0 &&
      o.x0 - o.y1 < x1 - y0 &&
      x0 - z1 * Iso.rise < o.x1 - o.z0 * Iso.rise &&
      o.x0 - o.z1 * Iso.rise < x1 - z0 * Iso.rise &&
      y0 - z1 * Iso.rise < o.y1 - o.z0 * Iso.rise &&
      o.y0 - o.z1 * Iso.rise < y1 - z0 * Iso.rise;

  double get depth => x0 + y0 + x1 + y1;
}

/// One filled or stroked shape.
class const _Mark(
  final Path path,
  final Color color, [
  final double stroke = 0,
]);

/// Something that stands on the floor and is drawn in one go.
///
/// Its shapes are recorded once, at full colour and once more when dimmed. Only
/// while it fades from one to the other is it drawn shape by shape.
class Piece {
  Piece(this._t, {this.zone, this.near, this.base = 0, this.mover});

  /// The zone it is lifted with. Null for the building itself.
  final Zone? zone;

  /// The zone that keeps it from dimming when that is not its own.
  final Zone? near;

  /// Height of the floor it stands on.
  final double base;

  /// The spot whose person moves this piece.
  final int? mover;
  final MapTones _t;
  final List<_Mark> _marks = [];
  final Path _shadows = Path();
  Block? _bounds;
  ui.Picture? _clear;
  ui.Picture? _dimmed;

  Block get bounds => _bounds!;

  /// Whether people have to walk around it. Floors and things overhead are not
  /// in the way.
  bool get blocks =>
      base > 0 && bounds.z1 - base > .1 && bounds.z0 - base < 1.3;

  void _grow(Block b) => _bounds = _bounds?.union(b) ?? b;

  /// [dim] fades it toward the ground, [alpha] makes it see-through.
  void paint(Canvas canvas, {double dim = 0, double alpha = 1}) {
    if (alpha >= 1 && dim <= 0) {
      canvas.drawPicture(_clear ??= _record(0));
    } else if (alpha >= 1 && dim >= 1) {
      canvas.drawPicture(_dimmed ??= _record(1));
    } else {
      _draw(canvas, dim.clamp(0, 1), alpha);
    }
  }

  ui.Picture _record(double dim) {
    final recorder = ui.PictureRecorder();
    _draw(Canvas(recorder), dim, 1);
    return recorder.endRecording();
  }

  void _draw(Canvas canvas, double dim, double alpha) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final m in _marks) {
      final color = _t.faded(m.color, dim);
      paint
        ..color = alpha < 1 ? color.withValues(alpha: color.a * alpha) : color
        ..style = m.stroke > 0 ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = m.stroke;
      canvas.drawPath(m.path, paint);
    }
    // All shadows are one path, so they don't get darker where they overlap.
    canvas.drawPath(
      _shadows,
      Paint()
        ..color = _t.shadow.withValues(
          alpha: _t.shadow.a * (1 - dim * .6) * alpha,
        ),
    );
  }

  // ---------------------------------------------------------------- shapes

  Path _outline(List<Spatial> points, {bool close = true}) => Path()
    ..addPolygon([
      for (final (x, y, z) in points) Iso.at(x, y, z + base),
    ], close);

  /// Any flat shape.
  void flat(List<Spatial> points, Color color) =>
      _marks.add(_Mark(_outline(points), color));

  /// A rectangle lying at height [z].
  void patch(
    double x0,
    double y0,
    double x1,
    double y1,
    double z,
    Color color,
  ) => flat([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], color);

  /// A rectangle on a wall that faces the lower left.
  void onFront(
    double x0,
    double x1,
    double z0,
    double z1,
    double y,
    Color color,
  ) => flat([(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], color);

  /// A rectangle on a wall that faces the lower right.
  void onSide(
    double y0,
    double y1,
    double z0,
    double z1,
    double x,
    Color color,
  ) => flat([(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)], color);

  /// A bar, a cable or a painted line.
  void tube(List<Spatial> points, double width, Color color) {
    _marks.add(_Mark(_outline(points, close: false), color, width));
    for (final (x, y, z) in points) {
      _grow(Block(x, y, z + base, x, y, z + base));
    }
  }

  /// The shadow that a block of height [h] throws on this floor.
  void shadow(double x0, double y0, double x1, double y1, double h) {
    final dx = h * .42;
    final dy = -h * .1;
    const z = ClubPlan.tile;
    _shadows.addPath(
      _outline([
        (x0, y0, z),
        (x0 + dx, y0 + dy, z),
        (x1 + dx, y0 + dy, z),
        (x1 + dx, y1 + dy, z),
        (x1, y1, z),
        (x0, y1, z),
      ]),
      Offset.zero,
    );
  }

  /// A block with a top, a left side and a right side.
  void box(
    double x0,
    double y0,
    double x1,
    double y1,
    double z0,
    double z1,
    Color color,
  ) {
    // The whole outline first, so no background shines through the seams.
    flat([
      (x0, y0, z1),
      (x1, y0, z1),
      (x1, y0, z0),
      (x1, y1, z0),
      (x0, y1, z0),
      (x0, y1, z1),
    ], _t.right(color));
    onFront(x0, x1, z0, z1, y1, _t.left(color));
    patch(x0, y0, x1, y1, z1, color);
    _grow(Block(x0, y0, z0 + base, x1, y1, z1 + base));
  }

  /// A block on any footprint. [foot] runs clockwise seen from above.
  void prism(List<Offset> foot, double z0, double z1, Color color) {
    sides(foot, z0, z1, color);
    flat([for (final p in foot) (p.dx, p.dy, z1)], color);
  }

  /// The sides of a [prism], without its top.
  void sides(List<Offset> foot, double z0, double z1, Color color) {
    for (var i = 0; i < foot.length; i++) {
      final a = foot[i];
      var b = foot[(i + 1) % foot.length];
      final d = b - a;
      // Outward normal of a clockwise edge. Only sides that face us show.
      final n = Offset(d.dy, -d.dx) / d.distance;
      if (n.dx + n.dy <= .001) continue;
      final nx = math.max(n.dx, 0.0);
      final ny = math.max(n.dy, 0.0);
      // A little overlap hides the seam with the next side.
      final next = foot[(i + 2) % foot.length] - b;
      if (next.dy - next.dx > .001) {
        b += next * math.min(.5, .03 / next.distance);
      }
      flat([
        (a.dx, a.dy, z1),
        (b.dx, b.dy, z1),
        (b.dx, b.dy, z0),
        (a.dx, a.dy, z0),
      ], Color.lerp(_t.left(color), _t.right(color), nx / (nx + ny))!);
    }
    for (final p in foot) {
      _grow(Block(p.dx, p.dy, z0 + base, p.dx, p.dy, z1 + base));
    }
  }

  /// A cylinder standing on the floor.
  void drum(
    double x,
    double y,
    double r,
    double z0,
    double z1,
    Color color, {
    int sides = 20,
  }) => prism(
    [
      for (var i = 0; i < sides; i++)
        Offset(x, y) + Offset.fromDirection(i * 2 * math.pi / sides, r),
    ],
    z0,
    z1,
    color,
  );

  /// A round shape in the plane of [u] and [v].
  void _round(
    Spatial at,
    double r,
    Offset u,
    Offset v,
    Color color, [
    double stroke = 0,
  ]) {
    final c = Iso.at(at.$1, at.$2, at.$3 + base);
    final m = Matrix4.identity()
      ..setEntry(0, 0, u.dx)
      ..setEntry(1, 0, u.dy)
      ..setEntry(0, 1, v.dx)
      ..setEntry(1, 1, v.dy)
      ..setEntry(0, 3, c.dx)
      ..setEntry(1, 3, c.dy);
    final circle = Path()
      ..addOval(Rect.fromCircle(center: Offset.zero, radius: r));
    _marks.add(_Mark(circle.transform(m.storage), color, stroke));
  }

  /// A circle on the floor.
  void dot(double x, double y, double z, double r, Color color) =>
      _round((x, y, z), r, const Offset(1, .5), const Offset(-1, .5), color);

  /// A disc facing the lower right, such as a plate on a bar along x.
  void wheel(
    double x,
    double y,
    double z,
    double r,
    double thick,
    Color color, {
    Color? hub,
  }) {
    const u = Offset(-1, .5);
    const v = Offset(0, -Iso.rise);
    _round((x, y, z), r, u, v, _t.bright(color, .24));
    _round((x + thick, y, z), r, u, v, color);
    if (hub != null) _round((x + thick, y, z), r * .28, u, v, hub);
    _grow(Block(x, y - r, z - r + base, x + thick, y + r, z + r + base));
  }

  /// A barbell along x with [plates] on each side, from the inside out.
  void barbell(
    double x,
    double y,
    double z,
    List<Plate> plates, {
    double half = 1.05,
    double r = .42,
  }) {
    const thick = .13;
    const sleeve = .22;
    final load = plates.length * (thick + .03);
    void side(double from, Iterable<Plate> order) {
      var at = from;
      for (final p in order) {
        final size = p == Plate.white || p == Plate.green ? r * .78 : r;
        wheel(at, y, z, size, thick, p.fill, hub: _t.steel);
        at += thick + .03;
      }
    }

    tube([(x - half, y, z), (x - half + sleeve, y, z)], .1, _t.steel);
    side(x - half + sleeve, plates.reversed);
    tube(
      [(x - half + sleeve + load, y, z), (x + half - sleeve - load, y, z)],
      .1,
      _t.steel,
    );
    side(x + half - sleeve - load, plates);
    tube([(x + half - sleeve, y, z), (x + half, y, z)], .1, _t.steel);
  }
}

/// What a person does at a [Spot], and for how many seconds.
enum Act {
  stand(3, 7),
  sit(12, 24),
  run(18, 40),
  ride(18, 40),
  row(15, 30),
  lift(10, 16),
  squat(9, 15),
  press(9, 15),
  curl(8, 13),
  pull(9, 16),
  push(9, 16),
  dance(60, 140),
  punch(12, 20),
  stretch(10, 18),
  soak(14, 26);

  const Act(this.least, this.most);

  final double least;
  final double most;

  /// Lies on the back with the head toward the back wall.
  bool get lying => this == press;
}

/// A place for one person.
class const Spot({
  required final int id,
  required final Zone zone,
  required final Act act,
  required final Offset at,

  /// Height above the corridors.
  required final double z,

  /// Free floor next to it, where people step on and off.
  required final Offset from,
});

/// The club as a list of pieces in drawing order, and the places for people.
class FloorModel {
  FloorModel._(this.tones) {
    final fitter = _Fitter(tones);
    shell = fitter.shell();
    pieces = fitter.build();
    spots = fitter.spots;
    zones = fitter.zones;
  }

  /// The model for one plate and brightness. Building it takes a few
  /// milliseconds, so the last few are kept and shared.
  factory FloorModel.of(
    Plate plate,
    Brightness brightness, {
    required bool onFloor,
  }) {
    final key = (plate, brightness, onFloor);
    final model =
        _recent.remove(key) ??
        FloorModel._(MapTones.of(plate, brightness, onFloor: onFloor));
    _recent[key] = model;
    if (_recent.length > 4) _recent.remove(_recent.keys.first);
    return model;
  }

  static final _recent = <(Plate, Brightness, bool), FloorModel>{};

  final MapTones tones;

  /// Slab and walls, from back to front. Everything stands in front of them.
  late final List<Piece> shell;
  late final List<Piece> pieces;
  late final List<Spot> spots;
  late final Map<Zone, ZoneFloor> zones;

  /// The way around the equipment. It is the same in every colour.
  WalkGrid get grid => _grid ??= WalkGrid([
    for (final p in pieces)
      if (p.blocks) p.bounds,
  ]);
  static WalkGrid? _grid;
}

/// The extra parts a zone shows when it is lifted.
class const ZoneFloor({
  /// The floor itself.
  required final Piece floor,

  /// Its edge in the role colour.
  required final Piece rim,

  /// The dark place it leaves behind.
  required final Piece pit,
});

/// Builds the club from the floor up.
class _Fitter {
  _Fitter(this.t);

  final MapTones t;
  final List<Piece> _pieces = [];
  final List<Spot> spots = [];
  final Map<Zone, ZoneFloor> zones = {};
  Zone _zone = Zone.frontDesk;

  /// The floor of the zone being fitted out. Takes shadows and markings.
  Piece get _floor => zones[_zone]!.floor;

  Piece _part({int? mover}) {
    final p = Piece(t, zone: _zone, base: ClubPlan.tile, mover: mover);
    _pieces.add(p);
    return p;
  }

  int _spot(Act act, double x, double y, {double z = 0, Offset? from}) {
    final at = Offset(x, y);
    spots.add(
      Spot(
        id: spots.length,
        zone: _zone,
        act: act,
        at: at,
        z: z + ClubPlan.tile,
        from: from ?? at,
      ),
    );
    return spots.length - 1;
  }

  List<Piece> build() {
    _entrance();
    for (final zone in Zone.values) {
      _zone = zone;
      final area = ClubPlan.areas[zone]!;
      final foot = _rounded(area, const [.35, .35, .35, .35]);
      const h = ClubPlan.tile;
      zones[zone] = ZoneFloor(
        floor: Piece(t, zone: zone)
          ..prism(foot, 0, h, switch (zone) {
            Zone.frontDesk => t.terrazzo,
            Zone.platforms || Zone.strength => t.rubber,
            Zone.machines => t.carpet,
            Zone.cardio => t.vinyl,
            Zone.studio => t.maple,
            Zone.recovery => t.coolTile,
            Zone.lockers => t.tile,
          }),
        rim: Piece(t, zone: zone)..sides(foot, 0, h, t.accent),
        pit: Piece(t)..flat([for (final p in foot) (p.dx, p.dy, 0)], t.pit),
      );
      _pieces.add(_floor);
      switch (zone) {
        case Zone.frontDesk:
          _frontDesk();
        case Zone.platforms:
          _platforms();
        case Zone.strength:
          _strength();
        case Zone.machines:
          _machines();
        case Zone.cardio:
          _cardio();
        case Zone.studio:
          _studio(area);
        case Zone.recovery:
          _recovery(area);
        case Zone.lockers:
          _lockers(area);
      }
    }
    return _inOrder(_pieces);
  }

  /// Sorts pieces so that everything is drawn after what it stands in front of.
  static List<Piece> _inOrder(List<Piece> pieces) {
    final left = [...pieces]
      ..sort((a, b) => a.bounds.depth.compareTo(b.bounds.depth));
    final done = <Piece>[];
    while (left.isNotEmpty) {
      final next = left.firstWhere(
        (p) => left.every(
          (o) =>
              identical(o, p) ||
              !o.bounds.meets(p.bounds) ||
              !o.bounds.isBehind(p.bounds) ||
              p.bounds.isBehind(o.bounds),
        ),
        orElse: () => left.first,
      );
      left.remove(next);
      done.add(next);
    }
    return done;
  }

  /// A rectangle with its own radius per corner, clockwise from the back.
  static List<Offset> _rounded(Rect r, List<double> radii) {
    const steps = 7;
    final corners = [
      (r.topLeft, const Offset(1, 1), math.pi),
      (r.topRight, const Offset(-1, 1), -math.pi / 2),
      (r.bottomRight, const Offset(-1, -1), 0.0),
      (r.bottomLeft, const Offset(1, -1), math.pi / 2),
    ];
    return [
      for (final (i, (corner, inward, start)) in corners.indexed)
        if (radii[i] == 0)
          corner
        else
          for (var s = 0; s <= steps; s++)
            corner +
                inward * radii[i] +
                Offset.fromDirection(start + s * math.pi / 2 / steps, radii[i]),
    ];
  }

  // -------------------------------------------------------------- building

  /// The slab, the wall with the mirrors and the wall with the windows.
  List<Piece> shell() {
    const w = ClubPlan.width;
    const d = ClubPlan.depth;
    const h = ClubPlan.wallHeight;
    const wall = ClubPlan.wall;
    final slab = Piece(t)
      ..prism(
        _rounded(const Rect.fromLTRB(0, 0, w, d), const [0, 0, 1, 0]),
        -ClubPlan.slab,
        0,
        t.slab,
      );
    final mirrors = Piece(t)..box(0, wall, wall, d, 0, h, t.wall);
    for (var i = 0; i < 4; i++) {
      final y = 5.55 + i * 1.4;
      mirrors
        ..onSide(y, y + 1.34, .35, 1.65, wall, t.deep(t.glass, .18))
        ..flat([
          (wall, y + .5, 1.65),
          (wall, y + .8, 1.65),
          (wall, y + 1.2, .35),
          (wall, y + .9, .35),
        ], t.deep(t.glass, .04));
    }
    final windows = Piece(t)..box(0, 0, w, wall, 0, h, t.wall);
    for (var i = 0; i < 8; i++) {
      final x = 7.35 + i * 1.68;
      windows
        ..onFront(x, x + 1.5, .5, 1.62, wall, t.glass)
        ..flat([
          (x + .5, wall, 1.62),
          (x + 1, wall, 1.62),
          (x + .5, wall, .5),
          (x, wall, .5),
        ], t.bright(t.glass, .3));
    }
    // Hides the seam where the two walls meet.
    mirrors.patch(0, wall * .7, wall, 1, h, t.wall);
    return [slab, windows, mirrors];
  }

  /// The doorstep and the door frame.
  void _entrance() {
    const w = ClubPlan.width;
    final y = ClubPlan.door.dy;
    Piece part() {
      final p = Piece(t, near: Zone.frontDesk);
      _pieces.add(p);
      return p;
    }

    part()
      ..box(w, y - 1.05, w + 1.2, y + 1.05, -ClubPlan.slab, -.08, t.slab)
      ..patch(w + .15, y - .75, w + 1, y + .75, -.08, t.accent);
    part()
      ..box(w - .16, y - .98, w, y - .82, 0, 1.7, t.wall)
      ..box(w - .16, y + .82, w, y + .98, 0, 1.7, t.wall)
      ..box(w - .2, y - 1.02, w + .04, y + 1.02, 1.7, 2, t.accent);
  }

  // ---------------------------------------------------------------- cardio

  void _cardio() {
    // Daylight on the floor.
    for (var i = 0; i < 8; i++) {
      final x = 7.35 + i * 1.68;
      _floor.flat([
        (x + .3, .8, ClubPlan.tile),
        (x + 1.5, .8, ClubPlan.tile),
        (math.min(x + 2.6, 20.6), 3.2, ClubPlan.tile),
        (math.min(x + 1.4, 20.6), 3.2, ClubPlan.tile),
      ], _white.withValues(alpha: .07));
    }
    for (var i = 0; i < 4; i++) {
      _treadmill(7.6 + i * 1.62, .95);
    }
    for (var i = 0; i < 5; i++) {
      _bike(14.5 + i * 1.25, 1.1, fan: i == 4);
    }
    _rower(9.2, 4);
    _rower(13.4, 4);
    _spot(Act.stand, 17.4, 4.1);
    _spot(Act.stand, 18.1, 3.8);
  }

  void _treadmill(double x, double y) {
    _floor.shadow(x, y + .1, x + .95, y + 2.2, .5);
    _part()
      ..box(x, y + .35, x + .95, y + 2.2, 0, .2, t.frame)
      ..patch(x + .13, y + .45, x + .82, y + 2.12, .2, t.pad);
    _part()
      ..tube([(x + .06, y + .5, .2), (x + .06, y + .2, 1)], .1, t.frame)
      ..tube([(x + .89, y + .5, .2), (x + .89, y + .2, 1)], .1, t.frame)
      ..box(x + .02, y + .08, x + .93, y + .24, .88, 1.28, t.frame)
      ..onFront(x + .17, x + .78, .98, 1.2, y + .24, t.glass);
    _spot(Act.run, x + .475, y + 1.25, z: .2, from: Offset(x + .475, y + 2.6));
  }

  void _bike(double x, double y, {bool fan = false}) {
    _floor.shadow(x + .2, y + .1, x + .44, y + 1.5, .6);
    final r = fan ? .46 : .34;
    _part()
      ..box(x + .24, y + .1, x + .4, y + 1.5, 0, .1, t.frame)
      ..wheel(
        x + .24,
        y + .45,
        r + .08,
        r,
        .12,
        fan ? t.accent : t.pad,
        hub: t.steel,
      )
      ..tube([(x + .32, y + 1.1, .1), (x + .32, y + 1.15, .55)], .1, t.frame)
      ..box(x + .17, y + 1, x + .47, y + 1.4, .5, .6, t.pad)
      ..tube([(x + .32, y + .5, .4), (x + .32, y + .4, 1)], .1, t.frame)
      ..tube([(x + .06, y + .45, 1), (x + .58, y + .45, 1)], .1, t.steel);
    _spot(Act.ride, x + .32, y + 1.2, z: .55, from: Offset(x + .32, y + 1.95));
  }

  void _rower(double x, double y) {
    _floor.shadow(x, y + .1, x + 2.5, y + .5, .3);
    _part()
      ..box(x, y + .1, x + .5, y + .5, 0, .55, t.frame)
      ..box(x + .5, y + .22, x + 2.5, y + .38, .12, .2, t.steel)
      ..box(x + 2.35, y + .1, x + 2.5, y + .5, 0, .12, t.frame);
    _spot(Act.row, x + 1.5, y + .32, z: .2, from: Offset(x + 1.5, y - .45));
  }

  // -------------------------------------------------------------- strength

  void _strength() {
    _dumbbells(7.4, 6.45, 3.7);
    _rack(9.55, 6.4, const [Plate.red, Plate.blue]);
    _rack(12.2, 6.4, const [Plate.yellow]);
    _bench(9.75, 8.45, const [Plate.blue]);
    _bench(11.45, 8.45, const [Plate.red]);
    _bench(13.15, 8.45, const [Plate.green], incline: true);
    _spot(Act.stand, 8.9, 10);
    _spot(Act.stand, 13.9, 8.1);
  }

  void _rack(double x, double y, List<Plate> load) {
    const h = 1.85;
    const w = 1.5;
    final spot = _spot(
      Act.squat,
      x + w / 2,
      y + .85,
      from: Offset(x + w / 2, y + 1.65),
    );
    _floor
      ..shadow(x - .05, y - .05, x + .05, y + .05, h)
      ..shadow(x + w - .05, y - .05, x + w + .05, y + .05, h)
      ..shadow(x - .05, y + 1.15, x + .05, y + 1.25, h)
      ..shadow(x + w - .05, y + 1.15, x + w + .05, y + 1.25, h);
    _part()
      ..tube(
        [(x, y, 0), (x, y, h), (x + w, y, h), (x + w, y, 0)],
        .14,
        t.accent,
      )
      ..tube([(x, y, .7), (x + w, y, .7)], .09, t.accent);
    _part(mover: spot)
        .barbell(x + w / 2, y + .74, .88, load, half: 1.18, r: .42);
    _part()
      ..tube([(x, y, h), (x, y + 1.2, h)], .12, t.accent)
      ..tube([(x + w, y, h), (x + w, y + 1.2, h)], .12, t.accent)
      ..tube(
        [
          (x, y + 1.2, 0),
          (x, y + 1.2, h),
          (x + w, y + 1.2, h),
          (x + w, y + 1.2, 0),
        ],
        .14,
        t.accent,
      );
  }

  void _bench(double x, double y, List<Plate> load, {bool incline = false}) {
    final spot = _spot(
      Act.press,
      x + .25,
      y + 1.62,
      z: .4,
      from: Offset(x + .25, y + 1.95),
    );
    _floor.shadow(x, y + .2, x + .5, y + 1.6, .35);
    _part()
      ..tube([(x - .2, y + .12, 0), (x - .2, y + .12, .9)], .1, t.frame)
      ..tube([(x + .7, y + .12, 0), (x + .7, y + .12, .9)], .1, t.frame);
    _part()
      ..box(x + .1, y + .3, x + .4, y + 1.5, 0, .28, t.frame)
      ..box(x, y + .2, x + .5, y + 1.6, .28, .4, t.pad);
    _part(mover: spot).barbell(x + .25, y + .32, .9, load, half: .8, r: .32);
  }

  void _dumbbells(double x, double y, double length) {
    _floor.shadow(x, y, x + .55, y + length, .7);
    final rack = _part()
      ..box(x, y, x + .55, y + length, 0, .12, t.frame)
      ..box(x, y, x + .12, y + length, .12, .74, t.frame)
      ..box(x + .2, y, x + .55, y + length, .3, .38, t.frame);
    void shelf(double x0, double x1, double z) {
      for (var i = 0; i < 9; i++) {
        final s = .13 + i * .014;
        final at = y + .1 + i * .4;
        rack.box(x0, at, x1, at + s * 1.5, z, z + s, t.steel);
      }
    }

    shelf(x + .2, x + .5, .38);
    rack.box(x, y, x + .3, y + length, .66, .74, t.frame);
    shelf(x, x + .28, .74);
    for (final at in const [.6, 1.9, 3.1]) {
      _spot(Act.curl, x + 1.15, y + at);
    }
  }

  // -------------------------------------------------------------- machines

  void _machines() {
    _crossover(15.45, 6.45);
    _seated(18.95, 6.45, height: 1.75, act: Act.pull);
    _legPress(15.5, 8.5);
    _cableRow(17.15, 8.4);
    _seated(18.35, 8.4, height: 1.3, act: Act.push);
    _seated(19.6, 8.4, height: 1.3, act: Act.push);
    _spot(Act.stand, 18.4, 7.1);
    _spot(Act.stand, 20.3, 7.9);
  }

  /// A stack of weights that slides up its rails.
  void _stack(Piece tower, int spot, double x, double y, double height) {
    tower.onFront(x, x + .5, .1, height, y, t.deep(t.frame, .6));
    _part(mover: spot).box(x + .08, y, x + .42, y + .05, .12, .55, t.steel);
  }

  void _seated(double x, double y, {required double height, required Act act}) {
    final spot = _spot(
      act,
      x + .45,
      y + .95,
      z: .38,
      from: Offset(x + .45, y + 1.6),
    );
    _floor
      ..shadow(x, y, x + .9, y + .35, height)
      ..shadow(x + .2, y + .7, x + .7, y + 1.2, .4);
    final tower = _part()..box(x, y, x + .9, y + .35, 0, height, t.frame);
    _stack(tower, spot, x + .2, y + .35, height - .15);
    _part().box(x + .2, y + .72, x + .7, y + 1.2, 0, .38, t.pad);
  }

  void _crossover(double x, double y) {
    const w = 2.7;
    const h = 1.85;
    final spot = _spot(Act.pull, x + w / 2, y + .75);
    _floor
      ..shadow(x, y, x + .4, y + .4, h)
      ..shadow(x + w - .4, y, x + w, y + .4, h);
    final left = _part()..box(x, y, x + .4, y + .4, 0, h, t.frame);
    left.onFront(x + .08, x + .32, .1, h - .2, y + .4, t.deep(t.frame, .6));
    _part(mover: spot).box(x + .1, y + .4, x + .3, y + .44, .15, .6, t.steel);
    _part().box(x + .4, y + .1, x + w - .4, y + .25, h - .15, h, t.frame);
    final right = _part()..box(x + w - .4, y, x + w, y + .4, 0, h, t.frame);
    right.onFront(
      x + w - .32,
      x + w - .08,
      .1,
      h - .2,
      y + .4,
      t.deep(t.frame, .6),
    );
    _part(mover: spot)
        .box(x + w - .3, y + .4, x + w - .1, y + .44, .15, .6, t.steel);
  }

  void _legPress(double x, double y) {
    _floor.shadow(x, y, x + 1, y + 1.7, .5);
    // The sled climbs away from the seat.
    _part()
      ..box(x + .1, y, x + .9, y + .15, 0, 1.15, t.frame)
      ..tube([(x + .15, y + .1, 1.1), (x + .15, y + 1.1, .2)], .1, t.steel)
      ..tube([(x + .85, y + .1, 1.1), (x + .85, y + 1.1, .2)], .1, t.steel)
      ..wheel(x + .95, y + .45, .7, .32, .12, Plate.red.fill, hub: t.steel);
    _part().box(x + .2, y + 1.05, x + .8, y + 1.7, 0, .35, t.pad);
    _spot(Act.push, x + .5, y + 1.35, z: .35, from: Offset(x + 1.25, y + 1.6));
  }

  void _cableRow(double x, double y) {
    final spot = _spot(
      Act.pull,
      x + .3,
      y + 1.25,
      z: .3,
      from: Offset(x - .3, y + 1.6),
    );
    _floor
      ..shadow(x, y, x + .6, y + .3, .9)
      ..shadow(x + .1, y + .7, x + .5, y + 1.7, .3);
    final tower = _part()..box(x, y, x + .6, y + .3, 0, .95, t.frame);
    _stack(tower, spot, x + .05, y + .3, .85);
    _part().box(x + .08, y + .8, x + .52, y + 1.7, 0, .3, t.pad);
  }

  // ------------------------------------------------------------- platforms

  void _platforms() {
    const loads = [
      [Plate.red, Plate.white],
      [Plate.blue],
      [Plate.yellow, Plate.green],
      [Plate.green],
      [Plate.red],
      [Plate.blue, Plate.white],
    ];
    for (var i = 0; i < 6; i++) {
      _platform(7.33 + (i % 3) * 2.68, 11.72 + (i ~/ 3) * 2.18, loads[i]);
    }
  }

  void _platform(double x, double y, List<Plate> load) {
    const w = 2.56;
    const d = 2.0;
    const inset = .62;
    final p = _part()
      ..box(x, y, x + w, y + d, 0, .08, t.pad)
      ..patch(x + inset, y, x + w - inset, y + d, .08, t.oak);
    for (var i = 1; i < 4; i++) {
      final gx = x + inset + i * (w - inset * 2) / 4;
      p.tube([(gx, y + .02, .08), (gx, y + d, .08)], .03, t.deep(t.oak, .2));
    }
    final spot = _spot(Act.lift, x + w / 2, y + .62, z: .08);
    _part(mover: spot).barbell(x + w / 2, y + 1.24, .5, load);
    _spot(Act.stand, x + w - .28, y + .3, z: .08);
  }

  // ---------------------------------------------------------------- studio

  void _studio(Rect area) {
    const z = ClubPlan.tile;
    for (var x = area.left + .5; x < area.right; x += .6) {
      _floor.tube(
        [(x, area.top + .05, z), (x, area.bottom - .05, z)],
        .025,
        t.deep(t.maple, .14),
      );
    }
    _spot(Act.dance, 1.5, 7.8);
    for (var c = 0; c < 3; c++) {
      for (var r = 0; r < 4; r++) {
        // The punch bag stands in the near corner.
        if (c == 2 && r == 3) continue;
        final x = 2.35 + c * 1.25;
        final y = 5.8 + r * 1.35;
        _floor.patch(
          x,
          y,
          x + 1,
          y + .66,
          z,
          (c + r).isEven ? t.accent : t.pad,
        );
        _spot(Act.dance, x + .5, y + .33);
      }
    }
    _punchBag(5.35, 10.75);
    // Speakers either side of the mirrors.
    for (final y in [5.65, 10.5]) {
      _floor.shadow(.95, y, 1.3, y + .4, .6);
      _part()
        ..box(.95, y, 1.3, y + .4, 0, .75, t.pad)
        ..wheel(1.3, y + .2, .48, .13, .01, t.frame);
    }
  }

  void _punchBag(double x, double y) {
    final spot = _spot(Act.punch, x, y - .82);
    _floor.shadow(x - .18, y - .18, x + .18, y + .18, 1);
    _part(mover: spot)
      ..tube([(x, y, 1.3), (x, y, 1.8)], .05, t.steel)
      ..drum(x, y, .21, .45, 1.35, t.accent, sides: 16);
    _part()
      ..box(x + .32, y - .12, x + .56, y + .12, 0, .08, t.frame)
      ..tube([(x + .44, y, 0), (x + .44, y, 1.85), (x, y, 1.85)], .11, t.frame);
  }

  // -------------------------------------------------------------- recovery

  void _recovery(Rect area) {
    const z = ClubPlan.tile;
    for (var x = area.left + .6; x < area.right - .2; x += .6) {
      _floor.tube(
        [(x, area.top + .05, z), (x, area.bottom - .05, z)],
        .025,
        t.deep(t.coolTile, .12),
      );
    }
    for (var y = area.top + .6; y < area.bottom - .2; y += .6) {
      _floor.tube(
        [(area.left + .05, y, z), (area.right - .05, y, z)],
        .025,
        t.deep(t.coolTile, .12),
      );
    }
    _sauna(.95, 12.35);
    // Ice bath.
    _floor.shadow(4.35, 12.75, 5.5, 13.85, .5);
    final tub = _part()
      ..drum(4.9, 13.3, .84, 0, .66, t.chalk, sides: 28)
      ..dot(4.9, 13.3, .66, .72, t.deep(t.water, .3))
      ..dot(4.9, 13.36, .62, .66, t.water);
    for (final (x, y) in const [(4.5, 13.55), (5.25, 13.1), (5.1, 13.7)]) {
      tub.box(x - .1, y - .1, x + .1, y + .1, .6, .68, t.chalk);
    }
    _spot(Act.soak, 4.75, 13.2, z: .62, from: const Offset(3.8, 13.9));
    for (var i = 0; i < 2; i++) {
      final x = 1.6 + i * 2.2;
      _floor.patch(x, 15, x + 1.5, 15.66, z, i == 0 ? t.accent : t.pad);
      _spot(Act.stretch, x + .7, 15.3);
    }
    _spot(Act.stand, 3.55, 14.3);
  }

  void _sauna(double x, double y) {
    _floor.shadow(x, y, x + 2.3, y + 2.1, .3);
    final walls = _part()
      ..box(x, y, x + 2.3, y + .12, 0, 1.5, t.cedar)
      ..box(x, y, x + .12, y + 2.1, 0, 1.5, t.cedar);
    for (var i = 1; i < 5; i++) {
      final z = i * .3;
      final line = t.deep(t.cedar, .36);
      walls
        ..tube([(x + .12, y + .12, z), (x + 2.3, y + .12, z)], .025, line)
        ..tube([(x + .12, y + .12, z), (x + .12, y + 2.1, z)], .025, line);
    }
    final bench = t.bright(t.cedar, .14);
    _part()
      ..box(x + .12, y + .12, x + 2.3, y + .62, 0, .4, bench)
      ..box(x + .12, y + .62, x + .62, y + 2.1, 0, .4, bench);
    _part()
      ..box(x + 1.75, y + 1.1, x + 2.2, y + 1.55, 0, .45, t.pad)
      ..patch(x + 1.8, y + 1.15, x + 2.15, y + 1.5, .45, Plate.orange.fill);
    final from = Offset(x + 1.2, y + 2.4);
    _spot(Act.sit, x + .4, y + 1.5, z: .4, from: from);
    _spot(Act.sit, x + .95, y + .4, z: .4, from: from);
    _spot(Act.sit, x + 1.75, y + .4, z: .4, from: from);
  }

  // --------------------------------------------------------------- lockers

  void _lockers(Rect area) {
    const h = 1.4;
    _floor
      ..shadow(.95, .9, 5.85, 1.4, .8)
      ..shadow(.95, 1.4, 1.45, 4.2, .8);
    final line = t.deep(t.locker, .3);
    for (var i = 0; i < 7; i++) {
      final x = .95 + i * .7;
      _part()
        ..box(x, .9, x + .7, 1.4, 0, h, t.locker)
        ..tube([(x + .7, 1.4, .05), (x + .7, 1.4, h)], .03, line)
        ..tube([(x, 1.4, h / 2), (x + .7, 1.4, h / 2)], .03, line)
        ..tube([(x + .5, 1.4, h * .68), (x + .5, 1.4, h * .8)], .05, line)
        ..tube([(x + .5, 1.4, h * .2), (x + .5, 1.4, h * .32)], .05, line);
    }
    for (var i = 0; i < 4; i++) {
      final y = 1.4 + i * .7;
      _part()
        ..box(.95, y, 1.45, y + .7, 0, h, t.locker)
        ..tube([(1.45, y + .7, .05), (1.45, y + .7, h)], .03, line)
        ..tube([(1.45, y, h / 2), (1.45, y + .7, h / 2)], .03, line)
        ..tube([(1.45, y + .2, h * .68), (1.45, y + .2, h * .8)], .05, line)
        ..tube([(1.45, y + .2, h * .2), (1.45, y + .2, h * .32)], .05, line);
    }
    _floor.shadow(2.9, 2.85, 5.1, 3.3, .4);
    _part()
      ..box(3.1, 2.95, 3.25, 3.2, 0, .32, t.frame)
      ..box(4.75, 2.95, 4.9, 3.2, 0, .32, t.frame)
      ..box(2.9, 2.85, 5.1, 3.3, .32, .42, t.oak);
    _spot(Act.stand, 2.9, 1.85);
    _spot(Act.stand, 4.6, 1.85);
    _spot(Act.sit, 3.5, 3.1, z: .42, from: const Offset(3.5, 3.8));
    _spot(Act.sit, 4.5, 3.1, z: .42, from: const Offset(4.5, 3.8));
    _spot(Act.stand, 2.1, 3.4);
  }

  // ------------------------------------------------------------ front desk

  void _frontDesk() {
    // The entry gate between the lobby and the gym floor.
    for (final x in const [19.72, 20.5]) {
      _floor.shadow(x, 11.65, x + .14, 12.35, .5);
      _part()
        ..box(x, 11.65, x + .14, 12.35, 0, .7, t.frame)
        ..patch(x, 11.65, x + .14, 12.35, .7, t.steel);
    }
    const x0 = 16.95;
    const x1 = 19.55;
    _floor.shadow(x0, 13.4, x1, 14.05, .9);
    _spot(Act.stand, 18.1, 12.95);
    final desk = _part()
      ..box(x0, 13.4, x1, 14.05, 0, .9, t.accent)
      ..box(x0 - .1, 13.3, x1 + .1, 14.15, .9, 1, t.oak);
    for (var i = 1; i < 12; i++) {
      final x = x0 + i * (x1 - x0) / 12;
      desk.tube([(x, 14.05, .06), (x, 14.05, .84)], .03, t.right(t.accent));
    }
    _part()
      ..box(18.6, 13.5, 19.15, 13.6, 1.06, 1.5, t.pad)
      ..box(18.82, 13.55, 18.92, 13.7, 1, 1.08, t.pad);
    for (var i = 0; i < 2; i++) {
      final x = 17.35 + i * .85;
      _floor.shadow(x - .2, 14.6, x + .2, 15, .5);
      _part()
        ..tube([(x, 14.8, 0), (x, 14.8, .5)], .1, t.steel)
        ..drum(x, 14.8, .24, .48, .58, t.pad, sides: 14);
      _spot(Act.sit, x, 14.8, z: .58, from: Offset(x, 15.4));
    }
    _spot(Act.stand, 19.2, 14.75);
    _spot(Act.stand, 20.1, 14.4);
    _spot(Act.stand, 18.3, 15.6);
    _plant(20.2, 15.55);
    _plant(16.85, 12);
  }

  void _plant(double x, double y) {
    _floor.shadow(x - .25, y - .25, x + .25, y + .25, .8);
    _part()
      ..drum(x, y, .24, 0, .4, t.chalk, sides: 14)
      ..tube([(x, y, .4), (x - .28, y + .1, .95)], .17, t.deep(t.leaf, .2))
      ..tube([(x, y, .4), (x + .28, y - .1, .95)], .17, t.deep(t.leaf, .2))
      ..tube([(x, y, .4), (x + .05, y + .2, 1.15)], .18, t.leaf)
      ..tube([(x, y, .4), (x - .05, y - .15, 1.2)], .18, t.bright(t.leaf, .1));
  }
}

/// How a person holds themselves at one moment.
class const Stance({
  /// Feet above the floor. Less than 0 is sunk in, such as in the ice bath.
  final double hop = 0,

  /// Tilt in radians, clockwise in the picture.
  final double lean = 0,

  /// Height of the body. Less than 1 crouches or sits.
  final double tall = 1,

  /// Hands in picture units from the feet.
  final Offset left = atSide,
  final Offset right = atRight,

  /// 0 keeps the arms in, 1 shows them.
  final double arms = 0,

  /// How far the equipment has moved, in picture units.
  final Offset load = Offset.zero,

  /// Where the person is, compared with the spot. In world units.
  final Offset drift = Offset.zero,

  /// Holds a dumbbell in each hand.
  final bool dumbbells = false,
}) {
  static const atSide = Offset(-.34, -.55);
  static const atRight = Offset(.34, -.55);

  static Stance lerp(Stance a, Stance b, double t) {
    if (t <= 0) return a;
    if (t >= 1) return b;
    double mix(double a, double b) => a + (b - a) * t;
    return Stance(
      hop: mix(a.hop, b.hop),
      lean: mix(a.lean, b.lean),
      tall: mix(a.tall, b.tall),
      left: Offset.lerp(a.left, b.left, t)!,
      right: Offset.lerp(a.right, b.right, t)!,
      arms: mix(a.arms, b.arms),
      load: Offset.lerp(a.load, b.load, t)!,
      drift: Offset.lerp(a.drift, b.drift, t)!,
      dumbbells: b.dumbbells,
    );
  }

  /// Both hands on a bar along x with its middle at [bar].
  static Stance _onBar(
    Offset bar,
    double grip, {
    double lean = 0,
    double tall = 1,
    Offset load = Offset.zero,
  }) => Stance(
    lean: lean,
    tall: tall,
    left: bar + Offset(-grip, -grip / 2),
    right: bar + Offset(grip, grip / 2),
    arms: 1,
    load: load,
  );

  /// The stance of [act] after [t] seconds. [beat] counts the music in the
  /// studio, which everybody shares.
  factory Stance.of(Act act, double t, double beat) {
    switch (act) {
      case Act.stand:
        return Stance(
          lean: .035 * math.sin(t * 1.5),
          tall: 1 + .012 * math.sin(t * 2.7),
        );
      case Act.sit:
        return Stance(tall: .8, lean: .04 * math.sin(t * .9));
      case Act.run:
        final step = math.sin(t * 2.7 * math.pi);
        return Stance(
          hop: .1 * step.abs(),
          lean: .11,
          tall: .95 + .05 * step.abs(),
          left: Offset(-.4, -.74 + .14 * step),
          right: Offset(.46, -.74 - .14 * step),
          arms: 1,
        );
      case Act.ride:
        final push = math.sin(t * 1.4 * 2 * math.pi);
        return Stance(
          tall: .86 + .015 * push,
          lean: .16 + .05 * push,
          left: const Offset(.42, -1.02),
          right: const Offset(.88, -.8),
          arms: 1,
        );
      case Act.row:
        final pull = _cycle(t, const [(0, 0), (.7, 1), (.95, 1), (2.3, 0)]);
        final hands = Offset.lerp(
          const Offset(-.86, -.95),
          const Offset(-.34, -.72),
          pull,
        )!;
        return Stance(
          tall: .78,
          lean: -.26 + .56 * pull,
          left: hands + const Offset(-.1, .05),
          right: hands + const Offset(.1, -.05),
          arms: 1,
          drift: Offset(-.5 + .85 * pull, 0),
        );
      case Act.lift:
        return _lift(t);
      case Act.squat:
        final down = _cycle(t, const [
          (0, 0),
          (.4, 0),
          (1.15, 1),
          (1.3, 1),
          (1.85, 0),
          (2.5, 0),
        ]);
        final load = Offset(0, .36 * down);
        return _onBar(
          const Offset(.11, -1.11) + load,
          .5,
          tall: 1 - .31 * down,
          load: load,
        );
      case Act.press:
        // Takes the bar off the hooks once, then presses.
        final out = _ease(t / .5);
        final up = _cycle(t, const [
          (0, 1),
          (.9, 0),
          (1.05, 0),
          (1.6, 1),
          (2, 1),
        ]);
        final load = Offset(
          -.34 * out,
          .17 * out - (-.1 + .36 * up) * 1.2 * out,
        );
        return _onBar(
          const Offset(1.3, -1.25) + load,
          .32,
          lean: 1.107,
          tall: .9,
          load: load,
        );
      case Act.curl:
        final curl = .5 - .5 * math.cos(t * 2 * math.pi / 2.2);
        return Stance(
          lean: .03 * math.cos(t * 2 * math.pi / 2.2),
          left: Offset(-.42, -.5 - .5 * curl),
          right: Offset(.42, -1 + .5 * curl),
          arms: 1,
          dumbbells: true,
        );
      case Act.pull:
        final pull = _cycle(t, const [
          (0, 0),
          (.3, 0),
          (.9, 1),
          (1.2, 1),
          (2.3, 0),
        ]);
        return _onBar(
          Offset.lerp(const Offset(.3, -1.92), const Offset(.12, -1.16), pull)!,
          .42,
          tall: .84,
          lean: -.05 * pull,
          load: Offset(0, -.6 * pull),
        );
      case Act.push:
        final push = _cycle(t, const [
          (0, 0),
          (.3, 0),
          (.9, 1),
          (1.1, 1),
          (2.1, 0),
        ]);
        return _onBar(
          Offset.lerp(const Offset(.2, -.82), const Offset(.62, -1), push)!,
          .34,
          tall: .8,
          lean: .05 * push,
          load: Offset(0, -.45 * push),
        );
      case Act.dance:
        return _dance(beat);
      case Act.punch:
        return _punch(t);
      case Act.stretch:
        final side = math.sin(t * 1.1);
        return Stance(
          lean: .22 * side,
          left: Offset(-.62 + .52 * side, -1.7 - .12 * side),
          right: Offset(.62 + .52 * side, -1.7 + .12 * side),
          arms: 1,
        );
      case Act.soak:
        return Stance(
          hop: -.62 + .02 * math.sin(t * 1.8),
          lean: .05 * math.sin(t * .8),
        );
    }
  }

  /// Two deadlifts, then a clean and jerk.
  static Stance _lift(double t) {
    final p = t % 10.4;
    double bar;
    double tall;
    if (p < 5.4) {
      bar = _cycle(p % 2.7, const [
        (0, 0),
        (.35, 0),
        (.95, .55),
        (1.35, .55),
        (1.68, 0),
        (1.78, .05),
        (1.88, 0),
      ]);
      tall = .76 + .24 * (bar / .55);
    } else {
      final q = p - 5.4;
      bar = _keys(q, const [
        (.35, 0),
        (.8, .72),
        (1.5, .72),
        (1.68, .6),
        (1.9, 1.42),
        (2.9, 1.42),
        (3.25, 0),
        (3.37, .1),
        (3.49, 0),
      ]);
      tall = _keys(q, const [
        (.35, .76),
        (.8, 1),
        (1.5, 1),
        (1.68, .88),
        (1.9, 1),
        (3.4, 1),
        (4.3, 1),
        (4.9, .76),
      ]);
    }
    // The bar swings in toward the body on its way up.
    final near = _ease(bar / .9) * .36;
    final load = Offset(near, -near / 2 - bar * Iso.rise);
    final holding = p < 8.6 || p > 9.9;
    return Stance(
      tall: tall,
      left: holding ? const Offset(-.84, -.43) + load : atSide,
      right: holding ? const Offset(-.12, -.07) + load : atRight,
      arms: holding ? 1 : 0,
      load: load,
    );
  }

  /// The class: jumping jacks, squats and side steps, eight beats of each.
  static Stance _dance(double beat) {
    final p = beat % 1;
    final up = .5 - .5 * math.cos(p * 2 * math.pi);
    switch ((beat / 8).floor() % 3) {
      case 0:
        final angle = .5 + 2.1 * up;
        final reach = Offset(math.sin(angle) * .8, math.cos(angle) * .8);
        return Stance(
          hop: .2 * math.sin(p * math.pi),
          left: Offset(-.3 - reach.dx, -1 + reach.dy),
          right: Offset(.3 + reach.dx, -1 + reach.dy),
          arms: 1,
        );
      case 1:
        return Stance(
          tall: 1 - .3 * up,
          left: Offset(-.62, -.95 + .22 * up),
          right: Offset(.62, -.95 + .22 * up),
          arms: 1,
        );
      default:
        final side = math.sin(beat * math.pi);
        return Stance(
          hop: .06 * side.abs(),
          lean: .2 * side,
          left: Offset(-.55 + .25 * side, -1.15 - .35 * side),
          right: Offset(.55 + .25 * side, -1.15 + .35 * side),
          arms: 1,
          drift: Offset(.16 * side, -.16 * side),
        );
    }
  }

  /// Left, right, left, and a pause. The bag swings away from each hit.
  static Stance _punch(double t) {
    double jab(double at) =>
        _cycle(t - at + 2.4, const [(0, 0), (.1, 1), (.3, 0), (2.4, 0)], 2.4);
    final a = math.max(jab(.3), jab(1.1));
    final b = jab(.7);
    final swing = _cycle(t - .4 + 2.4, const [
      (0, 0),
      (.12, 1),
      (.5, .35),
      (.62, .9),
      (1, .3),
      (1.1, .9),
      (1.5, -.3),
      (1.9, .12),
      (2.4, 0),
    ], 2.4);
    return Stance(
      hop: .04 * math.sin(t * 9).abs(),
      lean: -.05 - .07 * (a + b),
      left: Offset.lerp(const Offset(-.4, -.88), const Offset(-.8, -.62), a)!,
      right: Offset.lerp(const Offset(.02, -.9), const Offset(-.62, -.56), b)!,
      arms: 1,
      load: Offset(-.12 * swing, .06 * swing),
    );
  }

  static double _ease(double t) {
    final x = t.clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  /// A value that eases through (time, value) pairs.
  static double _keys(double t, List<(double, double)> keys) {
    if (t <= keys.first.$1) return keys.first.$2;
    for (var i = 1; i < keys.length; i++) {
      final (t1, v1) = keys[i];
      if (t > t1) continue;
      final (t0, v0) = keys[i - 1];
      return v0 + (v1 - v0) * _ease((t - t0) / (t1 - t0));
    }
    return keys.last.$2;
  }

  /// [_keys], over and over. One round lasts until the last key.
  static double _cycle(
    double t,
    List<(double, double)> keys, [
    double? period,
  ]) => _keys(t % (period ?? keys.last.$1), keys);
}

/// Draws the little people: a body, a head and a headband, like the athlete in
/// the exercise figures.
class PawnArt {
  PawnArt(this._t);

  final MapTones _t;
  final Paint _fill = Paint();
  final Paint _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  /// Height in world units.
  static const height = 1.5;

  static final Path _body = Path()
    ..moveTo(-.25, -.1)
    ..quadraticBezierTo(-.25, .07, 0, .07)
    ..quadraticBezierTo(.25, .07, .25, -.1)
    ..lineTo(.35, -.86)
    ..cubicTo(.35, -1.28, -.35, -1.28, -.35, -.86)
    ..close();
  static final Path _head = Path()
    ..addOval(Rect.fromCircle(center: const Offset(0, -1.49), radius: .32));
  static final Path _bodyShade = _shadeOf(_body);
  static final Path _headShade = _shadeOf(_head);

  static Path _shadeOf(Path p) =>
      Path.combine(PathOperation.difference, p, p.shift(const Offset(-.17, 0)));

  /// [feet] is the floor under the person, in picture units.
  void paint(
    Canvas canvas,
    Offset feet,
    Stance s, {
    required bool accent,
    double dim = 0,
    double alpha = 1,
  }) {
    Color tone(Color c) => _t.faded(c, dim).withValues(alpha: alpha);
    final color = accent ? _t.accent : _t.chalk;
    final base = tone(color);
    final shade = tone(accent ? _t.deep(color, .26) : _t.chalkShade);
    if (s.hop > -.05) {
      // The shadow stays on the floor and shrinks when they leave it.
      final near = 1 - (s.hop * .5).clamp(0.0, .6);
      canvas.drawOval(
        Rect.fromCenter(center: feet, width: .86 * near, height: .4 * near),
        _fill
          ..color = _t.shadow.withValues(alpha: .34 * alpha * (1 - dim * .6)),
      );
    }
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    if (s.hop < 0) canvas.clipRect(const Rect.fromLTRB(-2, -3, 2, .08));
    canvas.save();
    canvas.translate(0, -s.hop * Iso.rise);
    canvas.rotate(s.lean);
    canvas.scale(1 + (1 - s.tall) * .35, s.tall);
    canvas
      ..drawPath(_body, _fill..color = base)
      ..drawPath(_bodyShade, _fill..color = shade);
    canvas.restore();
    if (s.arms > .05) _arms(canvas, s, base, shade, tone);
    canvas.translate(0, -s.hop * Iso.rise);
    canvas.rotate(s.lean);
    canvas.translate(0, (1 - s.tall) * 1.17);
    canvas
      ..drawPath(_head, _fill..color = base)
      ..drawPath(_headShade, _fill..color = shade)
      ..drawLine(
        const Offset(-.3, -1.56),
        const Offset(.3, -1.56),
        _line
          ..strokeCap = StrokeCap.butt
          ..color = tone(accent ? _t.chalk : _t.band)
          ..strokeWidth = .13,
      );
    canvas.restore();
  }

  void _arms(
    Canvas canvas,
    Stance s,
    Color base,
    Color shade,
    Color Function(Color) tone,
  ) {
    final cos = math.cos(s.lean);
    final sin = math.sin(s.lean);
    Offset shoulder(double x) {
      final y = -.97 * s.tall;
      return Offset(x * cos - y * sin, x * sin + y * cos - s.hop * Iso.rise);
    }

    _line
      ..strokeCap = StrokeCap.round
      ..strokeWidth = .17;
    for (final (from, to, color) in [
      (shoulder(-.27), s.left, base),
      (shoulder(.27), s.right, shade),
    ]) {
      final hand = Offset.lerp(from, to, s.arms)!;
      canvas.drawLine(from, hand, _line..color = color);
      if (!s.dumbbells) continue;
      const half = Offset(.13, .065);
      canvas.drawLine(hand - half, hand + half, _line..color = tone(_t.steel));
    }
  }
}

/// Knows where people can walk and finds ways around the equipment.
///
/// A walk keeps to the corridors, the zone it starts in and the zone it ends in,
/// so nobody strolls across a platform while someone is lifting.
class WalkGrid {
  WalkGrid(Iterable<Block> solids) {
    for (var i = 0; i < _zones.length; i++) {
      final p = _centre(i);
      final zone = ClubPlan.zoneAt(p);
      final onRim = p.dx > _edge.right || p.dy > _edge.bottom;
      _zones[i] = onRim ? _solid : zone?.index ?? _corridor;
    }
    for (final b in solids) {
      final x0 = ((b.x0 - _body) / _cell).floor().clamp(0, _columns - 1);
      final x1 = ((b.x1 + _body) / _cell).floor().clamp(0, _columns - 1);
      final y0 = ((b.y0 - _body) / _cell).floor().clamp(0, _rows - 1);
      final y1 = ((b.y1 + _body) / _cell).floor().clamp(0, _rows - 1);
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          _zones[y * _columns + x] = _solid;
        }
      }
    }
  }

  static const _cell = .25;

  /// Half the width of a person.
  static const _body = .1;
  static const _columns = ClubPlan.width ~/ _cell + 1;
  static const _rows = ClubPlan.depth ~/ _cell + 1;
  static const _corridor = -1;
  static const _solid = -2;

  /// The rim of the slab beyond this is no place to walk.
  static final _edge = ClubPlan.areas.values.reduce(
    (a, b) => a.expandToInclude(b),
  );

  /// The index of the zone of every cell, [_corridor] or [_solid].
  final Int8List _zones = Int8List(_columns * _rows);

  /// Corner points of a walk from [from] to [to], without the start.
  List<Offset> route(Offset from, Offset to) {
    final open = {
      _corridor,
      ?ClubPlan.zoneAt(from)?.index,
      ?ClubPlan.zoneAt(to)?.index,
    };
    if (_sees(from, to, open)) return [to];
    final start = _nearest(from, open);
    final goal = _nearest(to, open);
    // Floods the floor from the goal until it reaches the start.
    final next = Int32List(_zones.length)..fillRange(0, _zones.length, -1);
    final queue = Queue.of([goal]);
    next[goal] = goal;
    while (queue.isNotEmpty && next[start] < 0) {
      final at = queue.removeFirst();
      final x = at % _columns;
      for (final n in [
        if (x > 0) at - 1,
        if (x < _columns - 1) at + 1,
        if (at >= _columns) at - _columns,
        if (at < next.length - _columns) at + _columns,
      ]) {
        if (next[n] >= 0 || !open.contains(_zones[n])) continue;
        next[n] = at;
        queue.add(n);
      }
    }
    if (next[start] < 0) return [to];
    final cells = [
      from,
      for (var at = start; at != goal; at = next[at]) _centre(at),
      to,
    ];
    // Cuts every corner that can be cut.
    final way = <Offset>[];
    for (var i = 0; i < cells.length - 1;) {
      var j = cells.length - 1;
      while (j > i + 1 && !_sees(cells[i], cells[j], open)) {
        j--;
      }
      way.add(cells[j]);
      i = j;
    }
    return way;
  }

  static Offset _centre(int cell) =>
      Offset((cell % _columns + .5) * _cell, (cell ~/ _columns + .5) * _cell);

  /// Whether the straight way is clear. People may stand close to equipment, so
  /// the ends don't count.
  bool _sees(Offset a, Offset b, Set<int> open) {
    final d = b - a;
    final length = d.distance;
    for (var s = .35; s < length - .35; s += .12) {
      final p = a + d * (s / length);
      final cell = p.dy ~/ _cell * _columns + p.dx ~/ _cell;
      if (!open.contains(_zones[cell])) return false;
    }
    return true;
  }

  int _nearest(Offset p, Set<int> open) {
    var best = 0;
    var gap = double.infinity;
    for (var i = 0; i < _zones.length; i++) {
      if (!open.contains(_zones[i])) continue;
      final d = (_centre(i) - p).distanceSquared;
      if (d < gap) {
        gap = d;
        best = i;
      }
    }
    return best;
  }

  /// For checking the plan by eye.
  @visibleForTesting
  List<Offset> get solids => [
    for (var i = 0; i < _zones.length; i++)
      if (_zones[i] == _solid) _centre(i),
  ];
}

/// One person on the floor.
class Walker {
  Walker({
    required this.zone,
    required this.accent,
    required this.tempo,
    required this.lane,
    required this.at,
    this.wait = 0,
    this.drops = false,
  });

  /// The zone that counts this person, also while they are on the way there.
  Zone zone;

  /// Wears the role colour instead of chalk white.
  final bool accent;

  /// How briskly they do things, around 1.
  final double tempo;

  /// How far they keep to one side, so people don't walk through each other.
  final Offset lane;

  /// Seconds until they show up.
  double wait;

  /// Seconds since they showed up.
  double age = 0;

  /// Is set down from above instead of walking in.
  final bool drops;

  Offset at;
  Spot? spot;
  bool leaving = false;
  Stance stance = const Stance();

  Spot? _last;
  List<Offset> _route = const [];
  double _pace = 0;
  double _topPace = 1.5;
  double _stride = 0;
  double _since = 0;
  double _stay = 0;
  Stance _before = const Stance();
  double _blend = 1;

  bool get walking => _route.isNotEmpty;
  bool get visible => wait <= 0;
  bool get gone => leaving && !walking;

  /// 0 to 1 while they come and go.
  double get presence {
    final come = (age / (drops ? .1 : .3)).clamp(0.0, 1.0);
    if (!leaving || _route.length > 1) return come;
    return math.min(come, (_route.last - at).distance.clamp(0.0, 1.0));
  }

  /// Height above the floor while being set down.
  double get drop {
    const fall = .24;
    if (!drops || age >= fall) return 0;
    final t = age / fall;
    return 1.9 * (1 - t * t);
  }

  /// Body height after the landing: a short squash.
  double get squash {
    final t = age - .24;
    if (!drops || t < 0 || t > .6) return 1;
    return 1 - .3 * math.exp(-9 * t) * math.cos(22 * t);
  }

  void _change() {
    _before = stance;
    _blend = 0;
  }

  void _pose(Stance next, double dt) {
    _blend = math.min(1, _blend + dt / .25);
    stance = Stance.lerp(_before, next, Stance._ease(_blend));
  }

  void _walk(double dt) {
    final end = _route.length == 1 ? (_route.first - at).distance : 9.0;
    final goal = math.min(_topPace * tempo, .5 + end * 3.2);
    _pace += (goal - _pace) * (1 - math.exp(-dt * 9));
    var step = _pace * dt;
    _stride += step;
    while (step > 0 && walking) {
      final gap = _route.first - at;
      if (gap.distance <= step) {
        step -= gap.distance;
        at = _route.first;
        _route = _route.sublist(1);
      } else {
        at += gap * (step / gap.distance);
        step = 0;
      }
    }
    final swing = math.sin(_stride * math.pi / .5);
    _pose(Stance(hop: .08 * swing.abs(), lean: .085 * swing), dt);
    if (!walking && !leaving) {
      _pace = 0;
      _since = 0;
      _change();
    }
  }
}

/// Everybody in the club: who they are, where they go and what they do there.
class Crowd {
  Crowd(this._spots, this._grid, {int seed = 11}) : _rng = math.Random(seed);

  final List<Spot> _spots;
  final WalkGrid _grid;
  final math.Random _rng;
  final List<Walker> walkers = [];
  late final List<Walker?> _holders = List.filled(_spots.length, null);

  /// How far the equipment at each spot has moved, in picture units.
  late final List<Offset> loads = List.filled(_spots.length, Offset.zero);

  /// Brings the number of people per zone in line with [counts].
  ///
  /// People who are needed somewhere else walk there. New people come in by the
  /// door or, with [arrival], are set down where they train after that delay.
  void match(
    Map<Zone, int> counts, {
    double Function(Zone zone, int index)? arrival,
  }) {
    final spare = <Walker>[];
    final missing = <Zone>[];
    for (final zone in Zone.values) {
      final here = [
        for (final w in walkers)
          if (w.zone == zone && !w.leaving) w,
      ];
      // One spot stays free, or nobody could move.
      final room = _spots.where((s) => s.zone == zone).length - 1;
      final wanted = (counts[zone] ?? 0).clamp(0, room);
      for (var i = here.length; i < wanted; i++) {
        missing.add(zone);
      }
      spare.addAll(here.skip(wanted));
    }
    if (arrival != null) {
      for (final w in spare) {
        _release(w);
        walkers.remove(w);
      }
      final index = <Zone, int>{};
      for (final zone in missing) {
        final i = index.update(zone, (i) => i + 1, ifAbsent: () => 0);
        _place(zone, arrival(zone, i));
      }
      return;
    }
    for (final w in spare) {
      if (missing.isEmpty) {
        _leave(w);
      } else {
        w.zone = missing.removeAt(0);
        _send(w, _choose(w.zone), 3.2);
      }
    }
    for (final (i, zone) in missing.indexed) {
      final w = _person(zone, ClubPlan.outside, wait: i * .42);
      _send(w, _choose(zone), 3.2);
    }
  }

  Walker _person(Zone zone, Offset at, {double wait = 0, bool drops = false}) {
    final w = Walker(
      zone: zone,
      accent: walkers.length % 5 == 1 || walkers.length % 5 == 4,
      tempo: .88 + _rng.nextDouble() * .24,
      lane: const Offset(1, 1) * (_rng.nextDouble() * .4 - .2),
      at: at,
      wait: wait,
      drops: drops,
    );
    walkers.add(w);
    return w;
  }

  void _place(Zone zone, double wait) {
    final spot = _choose(zone)!;
    final w = _person(zone, spot.at, wait: wait, drops: true);
    _hold(w, spot);
    w
      .._since = _rng.nextDouble() * 9
      .._stay = _time(spot.act) * (.25 + .75 * _rng.nextDouble())
      .._blend = 0;
  }

  /// Seconds of work before the next change.
  double _time(Act act) =>
      act.least + _rng.nextDouble() * (act.most - act.least);

  void _hold(Walker w, Spot spot) {
    _release(w);
    _holders[spot.id] = w;
    w.spot = spot;
  }

  void _release(Walker w) {
    final spot = w.spot;
    if (spot == null) return;
    _holders[spot.id] = null;
    w
      .._last = spot
      ..spot = null;
  }

  /// A free spot in [zone]: work first, unless [rest] is asked for.
  Spot? _choose(Zone zone, {bool rest = false}) {
    final free = [
      for (final s in _spots)
        if (s.zone == zone && _holders[s.id] == null) s,
    ];
    if (free.isEmpty) return null;
    final wanted = [
      for (final s in free)
        if ((s.act == Act.stand) == rest) s,
    ];
    final pool = wanted.isEmpty ? free : wanted;
    return pool[_rng.nextInt(pool.length)];
  }

  void _send(Walker w, Spot? to, double pace) {
    if (to == null) return;
    final way = _wayFrom(w, to.zone);
    _hold(w, to);
    w
      .._topPace = pace
      .._stay = _time(to.act)
      .._route = [
        ...way,
        ..._way(w, way.last, to.from),
        if (to.at != to.from) to.at,
      ]
      .._change();
  }

  /// The first steps: off the equipment, or in through the door and the gate.
  List<Offset> _wayFrom(Walker w, Zone to) {
    if (w.at.dx <= ClubPlan.width) return [w.spot?.from ?? w.at];
    return [ClubPlan.lobby, if (to != Zone.frontDesk) ClubPlan.gate];
  }

  /// The route of [w], shifted to their lane except at the end.
  List<Offset> _way(Walker w, Offset from, Offset to) {
    final way = _grid.route(from, to);
    for (var i = 0; i < way.length - 1; i++) {
      way[i] += w.lane;
    }
    return way;
  }

  void _leave(Walker w) {
    if (!w.visible) {
      _release(w);
      walkers.remove(w);
      return;
    }
    final from = w.spot?.from ?? w.at;
    final gate = w.zone == Zone.frontDesk ? ClubPlan.lobby : ClubPlan.gate;
    _release(w);
    w
      ..leaving = true
      .._topPace = 3.2
      .._route = [
        from,
        ..._way(w, from, gate),
        if (gate != ClubPlan.lobby) ClubPlan.lobby,
        ClubPlan.outside,
      ]
      .._change();
  }

  /// Moves everybody on by [dt] seconds. With [still], people only finish being
  /// set down and then hold their pose.
  void tick(double dt, double beat, {bool still = false}) {
    for (final w in [...walkers]) {
      if (w.wait > 0) {
        w.wait -= dt;
        continue;
      }
      w.age += dt;
      if (w.drop > 0) continue;
      if (w.walking) {
        w._walk(dt);
        if (w.gone) walkers.remove(w);
        continue;
      }
      final spot = w.spot!;
      if (!still) {
        w
          .._since += dt * w.tempo
          .._stay -= dt;
      }
      // The class starts at the front and rolls to the back of the room.
      w._pose(Stance.of(spot.act, w._since, beat - spot.at.dx * .05), dt);
      loads[spot.id] = w.stance.load;
      // Nobody walks off in the middle of a rep.
      if (w._stay <= 0 && w.stance.load.distance < .03) _moveOn(w);
    }
    for (var i = 0; i < loads.length; i++) {
      final holder = _holders[i];
      if (holder == null || holder.walking) {
        loads[i] = loads[i] * math.exp(-dt * 12);
      }
    }
  }

  void _moveOn(Walker w) {
    // After a set people step aside, then look for the next thing.
    final resting = w.spot?.act == Act.stand;
    final next = _choose(w.zone, rest: !resting && _rng.nextDouble() < .7);
    if (next == null) {
      w._stay = _time(Act.stand);
    } else {
      _send(w, next, 1.5);
    }
  }
}

/// A number on a spring, stepped by the clock of the scene.
class StepSpring {
  StepSpring(this._mass, [this.value = 0]) : target = value;

  final Mass _mass;
  double value;
  double target;
  double _speed = 0;

  bool get resting => value == target && _speed == 0;

  /// Skips the movement.
  void finish() {
    value = target;
    _speed = 0;
  }

  void step(double dt) {
    if (resting) return;
    final sim = SpringSimulation(_mass.spring, value, target, _speed);
    value = sim.x(dt);
    _speed = sim.dx(dt);
    if ((value - target).abs() < .002 && _speed.abs() < .02) finish();
  }
}

/// The model in motion. Steps the crowd, the springs and the build-up, and
/// draws the result in picture units with the back corner at the origin.
class FloorScene extends ChangeNotifier {
  FloorScene(this._model, Map<Zone, int> people, {required this.still})
    : crowd = Crowd(_model.spots, _model.grid) {
    crowd.match(people, arrival: (zone, i) => _landing(zone) + .12 + i * .035);
  }

  FloorModel _model;
  final Crowd crowd;

  /// People hold their pose.
  bool still;

  double _clock = 0;
  final Map<Zone, StepSpring> _lifts = {
    for (final z in Zone.values) z: StepSpring(Mass.kg15),
  };
  final Map<Zone, StepSpring> _presses = {
    for (final z in Zone.values) z: StepSpring(Mass.kg1),
  };
  final StepSpring _focus = StepSpring(Mass.kg5);
  final StepSpring _door = StepSpring(Mass.kg5);

  /// How high a selected zone rises.
  static const liftHeight = 1.25;
  static const _fallTime = .3;

  /// From the back of the room to the front.
  static const _order = [
    Zone.lockers,
    Zone.cardio,
    Zone.studio,
    Zone.strength,
    Zone.machines,
    Zone.recovery,
    Zone.platforms,
    Zone.frontDesk,
  ];

  /// When [zone] hits the floor during the build-up.
  static double _landing(Zone zone) =>
      .24 + _order.indexOf(zone) * .078 + _fallTime;

  /// Seconds since the build-up began.
  double get clock => _clock;

  /// When the last zone has landed and its people are in.
  static final double built = _landing(_order.last) + .45;

  set model(FloorModel model) {
    if (identical(model, _model)) return;
    _model = model;
    notifyListeners();
  }

  void select(Zone? zone) {
    for (final z in Zone.values) {
      _lifts[z]!.target = z == zone ? 1 : 0;
    }
    _focus.target = zone == null ? 0 : 1;
  }

  /// Gives under the finger, or stops doing so with null.
  void press(Zone? zone) {
    for (final z in Zone.values) {
      _presses[z]!.target = z == zone ? 1 : 0;
    }
  }

  void people(Map<Zone, int> counts) {
    if (still) {
      crowd.match(counts, arrival: (_, i) => i * .05);
    } else {
      crowd.match(counts);
    }
  }

  /// Jumps to the end of everything that is moving.
  void finish() {
    _clock = math.max(_clock, built + 2);
    for (final s in [..._lifts.values, ..._presses.values, _focus, _door]) {
      s.finish();
    }
    // Long enough for everybody to be set down.
    for (var i = 0; i < 4; i++) {
      crowd.tick(2, 0, still: true);
    }
    notifyListeners();
  }

  /// Whether nothing would change in the next frame.
  bool get resting =>
      still &&
      _clock > built + 1 &&
      _focus.resting &&
      _door.resting &&
      _lifts.values.every((s) => s.resting) &&
      _presses.values.every((s) => s.resting) &&
      crowd.walkers.every((w) => w.visible && w.age > 1 && !w.walking);

  void tick(double dt) {
    _clock += dt;
    for (final s in _lifts.values) {
      s.step(dt);
    }
    for (final s in _presses.values) {
      s.step(dt);
    }
    _focus.step(dt);
    crowd.tick(dt, _clock * 1.15, still: still);
    final near = crowd.walkers.any(
      (w) => w.visible && (w.at - ClubPlan.door).distance < 1.9,
    );
    _door
      ..target = near ? 1 : 0
      ..step(dt);
    notifyListeners();
  }

  /// How much of the lift has happened, 0 to 1.
  double focusOf(Zone zone) => _lifts[zone]!.value.clamp(0, 1);

  /// Height of the floor of [zone] above its normal place.
  double _heightOf(Zone zone) {
    final since = _clock - _landing(zone);
    final fall = _fall(since, 3.4);
    // It bounces off the slab instead of sinking in.
    return fall +
        _lifts[zone]!.value.abs() * liftHeight -
        _presses[zone]!.value * .14;
  }

  /// A heavy thing set down: it falls, lands, and barely bounces.
  static double _fall(double since, double from) {
    if (since < 0) {
      final t = (since + _fallTime) / _fallTime;
      return from * (1 - t * t);
    }
    const hop = .17;
    final t = since / hop;
    return t < 1 ? from * .05 * 4 * t * (1 - t) : 0;
  }

  /// The slab gives a little every time something lands on it.
  double get _dip {
    var dip = 0.0;
    for (final zone in _order) {
      final t = _clock - _landing(zone);
      if (t <= 0 || t > .7) continue;
      dip += .13 * math.exp(-8 * t) * math.sin(20 * t);
    }
    return dip;
  }

  /// Equipment jumps when its floor lands.
  double _hop(int index, double since) {
    if (since <= 0 || since > .5) return 0;
    final speed = 2 + (index * 37 % 11) / 11 * 2.4;
    return math.max(0, speed * since - 13 * since * since);
  }

  /// 1 while something is still invisible at the top of its fall.
  double _haze(double since) =>
      (1 - (since + _fallTime) / (_fallTime * .6)).clamp(0.0, 1.0);

  /// How much [zone] has faded because another one is selected. Null asks for
  /// the building.
  double dimOf(Zone? zone) =>
      _focus.value.clamp(0.0, 1.0) * (zone == null ? .8 : 1 - focusOf(zone));

  /// How far the whole model has given way, in picture units.
  Offset get sway => Offset(0, _dip * Iso.rise);

  /// The highest point of [zone] and everything on it between [left] and
  /// [right], in picture units.
  double roof(Zone zone, double left, double right) {
    final area = ClubPlan.areas[zone]!;
    // The far edges fall away to both sides of the back corner.
    final corner = area.left - area.top;
    final x = clampDouble(corner, left, math.max(left, right));
    final edge = x < corner ? area.left - x / 2 : area.top + x / 2;
    final height = switch (zone) {
      Zone.strength || Zone.machines => 2.0,
      Zone.frontDesk => 1.3,
      _ => 1.6,
    };
    return edge -
        (ClubPlan.tile + height + _heightOf(zone)) * Iso.rise +
        sway.dy;
  }

  /// A point over the middle of [zone], where its marker floats.
  Offset above(Zone zone, double height) {
    final c = ClubPlan.areas[zone]!.center;
    return Iso.at(c.dx, c.dy, ClubPlan.tile + height + _heightOf(zone)) + sway;
  }

  // --------------------------------------------------------------- drawing

  void paint(Canvas canvas) {
    canvas.save();
    canvas.translate(0, sway.dy);
    _paintShell(canvas);
    for (final zone in Zone.values) {
      final lift = focusOf(zone);
      if (lift > 0) {
        _model.zones[zone]!.pit.paint(canvas, alpha: math.min(1, lift * 3));
      }
    }
    final cast = _cast();
    var next = 0;
    final art = PawnArt(_model.tones);
    for (var i = 0; i <= _model.pieces.length; i++) {
      for (; next < cast.length && cast[next].slot == i; next++) {
        _paintPerson(canvas, art, cast[next]);
      }
      if (i < _model.pieces.length) _paintPiece(canvas, i);
    }
    canvas.restore();
  }

  void _paintShell(Canvas canvas) {
    for (final (i, p) in _model.shell.indexed) {
      // The slab rises into place, then the walls come down on it.
      final since = _clock - _fallTime - i * .07;
      if (since < -_fallTime) continue;
      final height = i == 0
          ? -1.6 * (1 - Mass.kg15.at(_clock))
          : _fall(since, 2.6);
      canvas.save();
      canvas.translate(0, -height * Iso.rise);
      p.paint(canvas, dim: math.max(dimOf(null), _haze(since) * 1.5));
      canvas.restore();
    }
  }

  void _paintPiece(Canvas canvas, int index) {
    final p = _model.pieces[index];
    final zone = p.zone;
    final since = _clock - _landing(zone ?? _order.last);
    if (since < -_fallTime) return;
    final parts = zone == null ? null : _model.zones[zone]!;
    final isFloor = identical(p, parts?.floor);
    final height =
        (zone == null ? _fall(since, 3.4) : _heightOf(zone)) +
        (isFloor ? 0 : _hop(index, since));
    final load = p.mover == null ? Offset.zero : crowd.loads[p.mover!];
    canvas.save();
    canvas.translate(load.dx, load.dy - height * Iso.rise);
    final dim = math.max(dimOf(zone ?? p.near), _haze(since) * 1.5);
    p.paint(canvas, dim: dim);
    if (isFloor && focusOf(zone!) > 0) {
      parts!.rim.paint(canvas, alpha: focusOf(zone));
    }
    canvas.restore();
  }

  /// People with the piece each of them has to be drawn before, back to front.
  List<_Cue> _cast() {
    final cast = [
      for (final w in crowd.walkers)
        if (w.visible) _cue(w),
    ]..sort((a, b) => a.bounds.depth.compareTo(b.bounds.depth));
    // Someone further back is never drawn later than the person in front.
    for (var i = cast.length - 2; i >= 0; i--) {
      for (var j = i + 1; j < cast.length; j++) {
        if (cast[j].slot < cast[i].slot &&
            cast[i].bounds.meets(cast[j].bounds)) {
          cast[i] = cast[i].before(cast[j].slot);
        }
      }
    }
    return cast..sort(
      (a, b) => a.slot != b.slot
          ? a.slot - b.slot
          : a.bounds.depth.compareTo(b.bounds.depth),
    );
  }

  _Cue _cue(Walker w) {
    final at = w.at + w.stance.drift;
    var z = 0.0;
    var lift = 0.0;
    Zone? on;
    for (final MapEntry(key: zone, value: area) in ClubPlan.areas.entries) {
      if (!area.contains(at)) continue;
      // Steps up over the edge of a zone.
      final edge = [
        at.dx - area.left,
        area.right - at.dx,
        at.dy - area.top,
        area.bottom - at.dy,
      ].reduce(math.min);
      final step = Stance._ease(edge / .3);
      on = zone;
      z = ClubPlan.tile * step;
      lift = _heightOf(zone) * step;
    }
    for (final spot in [w.spot, w._last]) {
      if (spot == null) continue;
      // Climbs on and off the equipment.
      final reach = math.max((spot.from - spot.at).distance, .4);
      final near = 1 - (at - w.stance.drift - spot.at).distance / reach;
      if (near > 0) z = math.max(z, z + (spot.z - z) * Stance._ease(near));
    }
    final lying = w.spot?.act.lying ?? false;
    final bounds = lying && !w.walking
        ? Block(at.dx - .2, at.dy - 1.4, z, at.dx + .2, at.dy, z + .4)
        : Block(
            at.dx - .18,
            at.dy - .18,
            z,
            at.dx + .18,
            at.dy + .18,
            z + PawnArt.height,
          );
    final slot = _model.pieces.indexWhere(
      (p) =>
          bounds.isBehind(p.bounds) &&
          !p.bounds.isBehind(bounds) &&
          p.bounds.meets(bounds),
    );
    return _Cue(
      w,
      bounds,
      slot < 0 ? _model.pieces.length : slot,
      Iso.at(at.dx, at.dy, z + lift),
      on,
    );
  }

  void _paintPerson(Canvas canvas, PawnArt art, _Cue cue) {
    final w = cue.walker;
    final s = w.stance;
    art.paint(
      canvas,
      cue.feet,
      w.drops && w.age < .9
          ? Stance(
              hop: s.hop + w.drop,
              lean: s.lean,
              tall: s.tall * w.squash,
              left: s.left,
              right: s.right,
              arms: s.arms,
              dumbbells: s.dumbbells,
            )
          : s,
      accent: w.accent,
      dim: dimOf(cue.on),
      alpha: w.presence,
    );
  }
}

/// A person who is ready to be drawn.
class const _Cue(
  final Walker walker,
  final Block bounds,

  /// Index of the first piece that stands in front of them.
  final int slot,
  final Offset feet,

  /// The zone they are standing on.
  final Zone? on,
) {
  _Cue before(int slot) => _Cue(walker, bounds, slot, feet, on);
}
