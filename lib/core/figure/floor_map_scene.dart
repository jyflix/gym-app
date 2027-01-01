/// The inside of the floor map: a model of the club, the people in it, and how
/// both of them move.
///
/// From the ground up: [Iso] is the camera and [ClubPlan] the floor plan. A
/// [Piece] is one object made of simple shapes, [FloorModel] is all of them in
/// drawing order and [PieceAtlas] turns them into one image. [Stance] and
/// [PawnArt] pose and draw a person, [WalkGrid] finds the way and [Crowd]
/// decides who does what. [FloorScene] sets it all in motion.
library;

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
import '../theme/type.dart';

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
  static const doorWidth = 1.64;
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
    required this.contact,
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
            contact: const Color(0x2E000000),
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
            contact: const Color(0x1227313D),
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

  /// Shadows on the floor, and one layer of the shadow around the building.
  final Color shadow;
  final Color contact;

  /// The floor under a lifted zone.
  final Color pit;

  Color left(Color c) => Color.lerp(c, shade, sides.$1)!;
  Color right(Color c) => Color.lerp(c, shade, sides.$2)!;
  Color deep(Color c, double by) => Color.lerp(c, shade, by)!;
  Color bright(Color c, double by) => Color.lerp(c, _white, by)!;

  /// How far a zone that is not selected fades toward the ground.
  static const fade = .66;

  Color faded(Color c, double dim) =>
      dim <= 0 ? c : Color.lerp(c, ground.withValues(alpha: c.a), dim * fade)!;
}

const _white = Color(0xFFFFFFFF);

/// Slow at both ends. Stays within 0 and 1.
double _ease(double t) {
  final x = clampDouble(t, 0, 1);
  return x * x * (3 - 2 * x);
}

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

  /// Whether this has to be drawn before [o], which covers part of it.
  bool isCoveredBy(Block o) => _isBehind(o) && !o._isBehind(this) && _meets(o);

  /// On the far side of [o], or under it.
  bool _isBehind(Block o) =>
      x1 <= o.x0 + _slack || y1 <= o.y0 + _slack || z1 <= o.z0 + _slack;

  /// Whether the two overlap in the picture.
  bool _meets(Block o) =>
      x0 - y1 < o.x1 - o.y0 &&
      o.x0 - o.y1 < x1 - y0 &&
      x0 - z1 * Iso.rise < o.x1 - o.z0 * Iso.rise &&
      o.x0 - o.z1 * Iso.rise < x1 - z0 * Iso.rise &&
      y0 - z1 * Iso.rise < o.y1 - o.z0 * Iso.rise &&
      o.y0 - o.z1 * Iso.rise < y1 - z0 * Iso.rise;

  /// How far to the front it is.
  double get depth => x0 + y0 + x1 + y1;
}

/// One filled or stroked shape.
class const _Mark(
  final Path path,
  final Color color, [
  final double stroke = 0,
]);

/// A word written on a side, in the plane that [transform] leads to.
class const _Lettering(
  final String text,
  final Color color,
  final Matrix4 transform,
) {
  void paint(Canvas canvas) {
    final word = TextPainter(
      text: TextSpan(
        text: text,
        style: KType.make(
          _size,
          weight: 840,
          width: 125,
          height: 1,
          spacing: _size * .12,
        ).tint(color),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas
      ..save()
      ..transform(transform.storage);
    word.paint(canvas, Offset.zero);
    canvas.restore();
    word.dispose();
  }

  /// Laid out at a normal size and scaled down, because tiny type is not laid
  /// out precisely.
  static const _size = 20.0;
}

/// Something that stands on the floor and is always drawn in one go.
///
/// Shapes are added in world units, measured from [origin] and [base].
class Piece {
  Piece(
    this._t, {
    this.zone,
    this.near,
    this.origin = Offset.zero,
    this.base = 0,
    this.mover,
  });

  /// The zone it is lifted with. Null for the building itself.
  final Zone? zone;

  /// The zone that keeps it from dimming when that is not its own.
  final Zone? near;
  final Offset origin;

  /// Height of the floor it stands on.
  final double base;

  /// The spot whose person moves this piece.
  final int? mover;
  final MapTones _t;
  final List<_Mark> _marks = [];
  final Path _shadows = Path();
  _Lettering? _lettering;
  Block? _bounds;

  /// The space it takes up in the world.
  Block get bounds => _bounds!;

  /// Whether people have to walk around it. Floors and things overhead are not
  /// in the way.
  bool get blocks =>
      base > 0 && bounds.z1 - base > .1 && bounds.z0 - base < 1.3;

  /// The part of the picture it covers.
  Rect get extent => _marks.fold(
    _shadows.getBounds(),
    (r, m) => r.isEmpty
        ? m.path.getBounds().inflate(m.stroke / 2)
        : r.expandToInclude(m.path.getBounds().inflate(m.stroke / 2)),
  );

  void paint(Canvas canvas, {double alpha = 1}) {
    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final m in _marks) {
      paint
        ..color = m.color.withValues(alpha: m.color.a * alpha)
        ..style = m.stroke > 0 ? PaintingStyle.stroke : PaintingStyle.fill
        ..strokeWidth = m.stroke;
      canvas.drawPath(m.path, paint);
    }
    // All shadows are one path, so they don't get darker where they overlap.
    canvas.drawPath(_shadows, Paint()..color = _t.shadow);
    _lettering?.paint(canvas);
  }

  // ---------------------------------------------------------------- shapes

  Offset _project(Spatial p) =>
      Iso.at(p.$1 + origin.dx, p.$2 + origin.dy, p.$3 + base);

  Path _outline(List<Spatial> points, {bool close = true}) =>
      Path()..addPolygon([for (final p in points) _project(p)], close);

  void _grow(double x0, double y0, double z0, double x1, double y1, double z1) {
    final b = Block(
      x0 + origin.dx,
      y0 + origin.dy,
      z0 + base,
      x1 + origin.dx,
      y1 + origin.dy,
      z1 + base,
    );
    _bounds = _bounds?.union(b) ?? b;
  }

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
      _grow(x, y, z, x, y, z);
    }
  }

  /// A word on a side that faces the lower left, [size] units tall.
  void lettering(
    String text,
    double x,
    double y,
    double z,
    double size,
    Color color,
  ) {
    final at = _project((x, y, z));
    final scale = size / _Lettering._size;
    _lettering = _Lettering(
      text,
      color,
      Matrix4.identity()
        ..setEntry(0, 0, scale)
        ..setEntry(1, 0, scale / 2)
        ..setEntry(1, 1, scale * Iso.rise)
        ..setEntry(0, 3, at.dx)
        ..setEntry(1, 3, at.dy),
    );
  }

  /// The shadow that a block on [foot] with height [h] throws on this floor.
  void shadow(Rect foot, double h) {
    final Rect(left: x0, top: y0, right: x1, bottom: y1) = foot;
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
    _grow(x0, y0, z0, x1, y1, z1);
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
      _grow(p.dx, p.dy, z0, p.dx, p.dy, z1);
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
    final c = _project(at);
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
    _grow(x, y - r, z - r, x + thick, y + r, z + r);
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
  serve(50, 120),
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
    door = fitter.door;
    stove = fitter.stove;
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
    if (_recent.length > 3) _recent.remove(_recent.keys.first);
    return model;
  }

  static final _recent = <(Plate, Brightness, bool), FloorModel>{};

  final MapTones tones;

  /// Slab and walls, from back to front. Everything stands in front of them.
  late final List<Piece> shell;
  late final List<Piece> pieces;
  late final List<Spot> spots;
  late final Map<Zone, ZoneFloor> zones;

  /// The door frame, and the stones in the sauna.
  late final Piece door;
  late final Piece stove;

  PieceAtlas? _atlas;
  double _asked = 0;

  /// The image of [shell] and then [pieces], for a canvas with [density] pixels
  /// per picture unit.
  PieceAtlas atlas(double density) {
    final last = _atlas;
    // While a map changes size, the last image will do.
    final settled = density == _asked;
    _asked = density;
    if (last != null && (last.density == density || !settled)) return last;
    last?.dispose();
    return _atlas = PieceAtlas([...shell, ...pieces], density, tones.ground);
  }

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

/// All pieces of a model, drawn once into one image.
///
/// Stamping a piece costs one textured quad instead of a dozen shapes, and
/// everything between two people goes out in a single call. That keeps a map
/// that never stops moving cheap.
class PieceAtlas {
  PieceAtlas(List<Piece> pieces, this.density, this._ground)
    : _homes = Float32List(pieces.length * 4),
      _corners = Float32List(pieces.length * 2),
      _transforms = Float32List(pieces.length * 4),
      _sources = Float32List(pieces.length * 4),
      _veils = Int32List(pieces.length) {
    _image = _draw(pieces);
  }

  /// Image pixels per picture unit.
  final double density;
  final Color _ground;
  late final ui.Image _image;

  /// Left, top, right and bottom of every piece in the image.
  final Float32List _homes;

  /// Where the top left corner of every piece belongs in the picture, in pixels.
  final Float32List _corners;

  // The stamps that wait for the next [flush], all with the same alpha.
  int _count = 0;
  double _alpha = 1;
  bool _veiled = false;
  final Float32List _transforms;
  final Float32List _sources;
  final Int32List _veils;
  final Paint _paint = Paint()..filterQuality = FilterQuality.low;

  ui.Image _draw(List<Piece> pieces) {
    final boxes = [for (final p in pieces) _pixels(p.extent)];
    // Fills shelves from the tallest piece to the flattest.
    final order = [for (var i = 0; i < pieces.length; i++) i]
      ..sort((a, b) => boxes[b].height.compareTo(boxes[a].height));
    final area = boxes.fold(0.0, (sum, b) => sum + b.width * b.height);
    final width = math.max(
      boxes.fold(0.0, (w, b) => math.max(w, b.width)),
      math.sqrt(area) * 1.15,
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    var at = Offset.zero;
    var shelf = 0.0;
    for (final i in order) {
      final box = boxes[i];
      if (at.dx + box.width > width) {
        at = Offset(0, at.dy + shelf);
        shelf = 0;
      }
      final home = at & box.size;
      _homes.setAll(i * 4, [home.left, home.top, home.right, home.bottom]);
      _corners.setAll(i * 2, [box.left, box.top]);
      canvas
        ..save()
        ..translate(home.left - box.left, home.top - box.top)
        ..scale(density);
      pieces[i].paint(canvas);
      canvas.restore();
      at += Offset(box.width, 0);
      shelf = math.max(shelf, box.height);
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(width.ceil(), (at.dy + shelf).ceil());
    picture.dispose();
    return image;
  }

  /// The whole pixels that cover [r], with one more on every side so that
  /// neighbours in the image don't bleed in.
  Rect _pixels(Rect r) => Rect.fromLTRB(
    (r.left * density).floorToDouble() - 1,
    (r.top * density).floorToDouble() - 1,
    (r.right * density).ceilToDouble() + 1,
    (r.bottom * density).ceilToDouble() + 1,
  );

  /// Puts a piece down, moved by [shift] picture units. [dim] fades it into the
  /// ground, [alpha] makes it see-through.
  void stamp(
    Canvas canvas,
    int piece,
    Offset shift, {
    double dim = 0,
    double alpha = 1,
  }) {
    if (alpha != _alpha) flush(canvas);
    _alpha = alpha;
    final at = _count * 4;
    // Whole pixels only, so that edges stay sharp.
    _transforms[at] = 1 / density;
    _transforms[at + 1] = 0;
    _transforms[at + 2] =
        (_corners[piece * 2] + (shift.dx * density).roundToDouble()) / density;
    _transforms[at + 3] =
        (_corners[piece * 2 + 1] + (shift.dy * density).roundToDouble()) /
        density;
    _sources.setRange(at, at + 4, _homes, piece * 4);
    _veils[_count] = _ground.withValues(alpha: dim * MapTones.fade).toARGB32();
    _veiled |= dim > 0;
    _count++;
  }

  /// Draws everything that was stamped since the last call.
  void flush(Canvas canvas) {
    if (_count == 0) return;
    canvas.drawRawAtlas(
      _image,
      Float32List.sublistView(_transforms, 0, _count * 4),
      Float32List.sublistView(_sources, 0, _count * 4),
      _veiled ? Int32List.sublistView(_veils, 0, _count) : null,
      // Lays the veil over the piece, but not around it.
      _veiled ? BlendMode.dstATop : null,
      null,
      _paint..color = _white.withValues(alpha: _alpha),
    );
    _count = 0;
    _veiled = false;
  }

  void dispose() => _image.dispose();
}

/// Builds the club from the floor up.
class _Fitter {
  _Fitter(this.t);

  final MapTones t;
  final List<Piece> _pieces = [];
  final List<Spot> spots = [];
  final Map<Zone, ZoneFloor> zones = {};
  late final Piece door;
  late final Piece stove;

  Zone _zone = Zone.frontDesk;

  /// Where the equipment that is being built stands.
  Offset _origin = Offset.zero;

  /// The floor of the zone that is being fitted out.
  Piece get _floor => zones[_zone]!.floor;

  void _at(double x, double y, VoidCallback build) {
    _origin = Offset(x, y);
    build();
    _origin = Offset.zero;
  }

  Piece _part({int? mover}) {
    final p = Piece(
      t,
      zone: _zone,
      origin: _origin,
      base: ClubPlan.tile,
      mover: mover,
    );
    _pieces.add(p);
    return p;
  }

  /// The shadow of a block of height [h].
  void _shadow(double x0, double y0, double x1, double y1, double h) =>
      _floor.shadow(Rect.fromLTRB(x0, y0, x1, y1).shift(_origin), h);

  int _spot(Act act, double x, double y, {double z = 0, Offset? from}) {
    final at = Offset(x, y);
    spots.add(
      Spot(
        id: spots.length,
        zone: _zone,
        act: act,
        at: at + _origin,
        z: z + ClubPlan.tile,
        from: (from ?? at) + _origin,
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
          _lockers();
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
      final next = left.indexWhere(
        (p) => !left.any((o) => o.bounds.isCoveredBy(p.bounds)),
      );
      done.add(left.removeAt(math.max(next, 0)));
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

  /// The slab, the wall with the windows and the wall with the mirrors.
  List<Piece> shell() {
    const w = ClubPlan.width;
    const d = ClubPlan.depth;
    const h = ClubPlan.wallHeight;
    const wall = ClubPlan.wall;
    final foot = _rounded(const Rect.fromLTRB(0, 0, w, d), const [0, 0, 1, 0]);
    final slab = Piece(t);
    // A soft edge where it meets the ground.
    for (final z in const [-1.05, -.95, -.85]) {
      slab.flat([for (final p in foot) (p.dx, p.dy, z)], t.contact);
    }
    slab
      ..prism(foot, -ClubPlan.slab, 0, t.slab)
      ..lettering('KNURL', 15.9, d, -.14, .5, t.bright(t.left(t.slab), .24));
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
    // Hides the seam where the two walls meet.
    mirrors.patch(0, wall * .7, wall, 1, h, t.wall);
    return [slab, windows, mirrors];
  }

  /// The doorstep and the door frame.
  void _entrance() {
    const post = .16;
    const half = ClubPlan.doorWidth / 2;
    Piece part() {
      final p = Piece(t, origin: ClubPlan.door, near: Zone.frontDesk);
      _pieces.add(p);
      return p;
    }

    part()
      ..box(0, -half - .2, 1.2, half + .2, -ClubPlan.slab, -.08, t.slab)
      ..patch(.15, -.75, 1, .75, -.08, t.accent);
    door = part()
      ..box(-post, -half - post, 0, -half, 0, 1.7, t.wall)
      ..box(-post, half, 0, half + post, 0, 1.7, t.wall)
      ..box(-.2, -half - .2, .04, half + .2, 1.7, 2, t.accent);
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
      _at(7.6 + i * 1.62, .95, _treadmill);
    }
    for (var i = 0; i < 4; i++) {
      _at(14.5 + i * 1.25, 1.1, () => _bike(.34, t.pad));
    }
    // The air bike has a fan for a front wheel.
    _at(19.5, 1.1, () => _bike(.46, t.accent));
    _at(9.2, 4, _rower);
    _at(13.4, 4, _rower);
    _spot(Act.stand, 17.4, 4.1);
    _spot(Act.stand, 18.1, 3.8);
  }

  void _treadmill() {
    _shadow(0, .1, .95, 2.2, .5);
    _part()
      ..box(0, .35, .95, 2.2, 0, .2, t.frame)
      ..patch(.13, .45, .82, 2.12, .2, t.pad);
    _part()
      ..tube(const [(.06, .5, .2), (.06, .2, 1)], .1, t.frame)
      ..tube(const [(.89, .5, .2), (.89, .2, 1)], .1, t.frame)
      ..box(.02, .08, .93, .24, .88, 1.28, t.frame)
      ..onFront(.17, .78, .98, 1.2, .24, t.glass);
    _spot(Act.run, .475, 1.25, z: .2, from: const Offset(.475, 2.6));
  }

  void _bike(double wheel, Color color) {
    _shadow(.2, .1, .44, 1.5, .6);
    _part()
      ..box(.24, .1, .4, 1.5, 0, .1, t.frame)
      ..wheel(.24, .45, wheel + .08, wheel, .12, color, hub: t.steel)
      ..tube(const [(.32, 1.1, .1), (.32, 1.15, .55)], .1, t.frame)
      ..box(.17, 1, .47, 1.4, .5, .6, t.pad)
      ..tube(const [(.32, .5, .4), (.32, .4, 1)], .1, t.frame)
      ..tube(const [(.06, .45, 1), (.58, .45, 1)], .1, t.steel);
    _spot(Act.ride, .32, 1.2, z: .55, from: const Offset(.32, 1.95));
  }

  void _rower() {
    _shadow(0, .1, 2.5, .5, .3);
    _part()
      ..box(0, .1, .5, .5, 0, .55, t.frame)
      ..box(.5, .22, 2.5, .38, .12, .2, t.steel)
      ..box(2.35, .1, 2.5, .5, 0, .12, t.frame);
    _spot(Act.row, 1.5, .32, z: .2, from: const Offset(1.5, -.45));
  }

  // -------------------------------------------------------------- strength

  void _strength() {
    _at(7.4, 6.45, _dumbbells);
    _at(9.55, 6.4, () => _rack(const [Plate.red, Plate.blue]));
    _at(12.2, 6.4, () => _rack(const [Plate.yellow]));
    _at(9.75, 8.45, () => _bench(const [Plate.blue]));
    _at(11.45, 8.45, () => _bench(const [Plate.red]));
    _at(13.15, 8.45, () => _bench(const [Plate.green]));
    _spot(Act.stand, 8.9, 10);
    _spot(Act.stand, 13.9, 8.1);
  }

  void _rack(List<Plate> load) {
    const h = 1.85;
    const w = 1.5;
    const d = 1.2;
    final spot = _spot(Act.squat, w / 2, .85, from: const Offset(w / 2, 1.65));
    for (final (x, y) in const [(0.0, 0.0), (w, 0.0), (0.0, d), (w, d)]) {
      _shadow(x - .05, y - .05, x + .05, y + .05, h);
    }
    _part()
      ..tube(const [(0, 0, 0), (0, 0, h), (w, 0, h), (w, 0, 0)], .14, t.accent)
      ..tube(const [(0, 0, .7), (w, 0, .7)], .09, t.accent);
    _part(mover: spot).barbell(w / 2, .74, .88, load, half: 1.18);
    _part()
      ..tube(const [(0, 0, h), (0, d, h)], .12, t.accent)
      ..tube(const [(w, 0, h), (w, d, h)], .12, t.accent)
      ..tube(const [(0, d, 0), (0, d, h), (w, d, h), (w, d, 0)], .14, t.accent);
  }

  void _bench(List<Plate> load) {
    _shadow(0, .2, .5, 1.6, .35);
    final spot = _spot(
      Act.press,
      .25,
      1.62,
      z: .4,
      from: const Offset(.25, 1.95),
    );
    _part()
      ..tube(const [(-.2, .12, 0), (-.2, .12, .9)], .1, t.frame)
      ..tube(const [(.7, .12, 0), (.7, .12, .9)], .1, t.frame);
    _part()
      ..box(.1, .3, .4, 1.5, 0, .28, t.frame)
      ..box(0, .2, .5, 1.6, .28, .4, t.pad);
    _part(mover: spot).barbell(.25, .32, .9, load, half: .8, r: .32);
  }

  void _dumbbells() {
    const length = 3.7;
    _shadow(0, 0, .55, length, .7);
    final rack = _part()
      ..box(0, 0, .55, length, 0, .12, t.frame)
      ..box(0, 0, .12, length, .12, .74, t.frame)
      ..box(.2, 0, .55, length, .3, .38, t.frame);
    // They get heavier toward the front.
    void shelf(double x0, double x1, double z) {
      for (var i = 0; i < 9; i++) {
        final size = .13 + i * .014;
        final y = .1 + i * .4;
        rack.box(x0, y, x1, y + size * 1.5, z, z + size, t.steel);
      }
    }

    shelf(.2, .5, .38);
    rack.box(0, 0, .3, length, .66, .74, t.frame);
    shelf(0, .28, .74);
    for (final y in const [.6, 1.9, 3.1]) {
      _spot(Act.curl, 1.15, y);
    }
  }

  // -------------------------------------------------------------- machines

  void _machines() {
    _at(15.45, 6.45, _crossover);
    _at(18.95, 6.45, () => _seated(Act.pull, 1.75));
    _at(15.5, 8.5, _legPress);
    _at(17.15, 8.4, _cableRow);
    _at(18.35, 8.4, () => _seated(Act.push, 1.3));
    _at(19.6, 8.4, () => _seated(Act.push, 1.3));
    _spot(Act.stand, 18.4, 7.1);
    _spot(Act.stand, 20.3, 7.9);
  }

  /// A tower with a stack of weights that slides up when [spot] works.
  void _tower(double x, double w, double d, double h, int spot) {
    final slot = math.min(.5, w - .16);
    final left = x + (w - slot) / 2;
    _shadow(x, 0, x + w, d, h);
    _part()
      ..box(x, 0, x + w, d, 0, h, t.frame)
      ..onFront(left, left + slot, .1, h - .15, d, t.deep(t.frame, .6));
    _part(
      mover: spot,
    ).box(left + slot * .15, d, left + slot * .85, d + .04, .12, .55, t.steel);
  }

  void _seated(Act act, double height) {
    final spot = _spot(act, .45, .95, z: .38, from: const Offset(.45, 1.6));
    _tower(0, .9, .35, height, spot);
    _shadow(.2, .7, .7, 1.2, .4);
    _part().box(.2, .72, .7, 1.2, 0, .38, t.pad);
  }

  void _crossover() {
    const w = 2.7;
    const h = 1.85;
    final spot = _spot(Act.pull, w / 2, .75);
    _tower(0, .4, .4, h, spot);
    _part().box(.4, .1, w - .4, .25, h - .15, h, t.frame);
    _tower(w - .4, .4, .4, h, spot);
  }

  void _legPress() {
    _shadow(0, 0, 1, 1.7, .5);
    // The sled climbs away from the seat.
    _part()
      ..box(.1, 0, .9, .15, 0, 1.15, t.frame)
      ..tube(const [(.15, .1, 1.1), (.15, 1.1, .2)], .1, t.steel)
      ..tube(const [(.85, .1, 1.1), (.85, 1.1, .2)], .1, t.steel)
      ..wheel(.95, .45, .7, .32, .12, Plate.red.fill, hub: t.steel);
    _part().box(.2, 1.05, .8, 1.7, 0, .35, t.pad);
    _spot(Act.push, .5, 1.35, z: .35, from: const Offset(1.25, 1.6));
  }

  void _cableRow() {
    final spot = _spot(Act.push, .3, 1.25, z: .3, from: const Offset(-.3, 1.6));
    _tower(0, .6, .3, .95, spot);
    _shadow(.1, .7, .5, 1.7, .3);
    _part().box(.08, .8, .52, 1.7, 0, .3, t.pad);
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
    for (final (i, load) in loads.indexed) {
      _at(
        7.33 + (i % 3) * 2.68,
        11.72 + (i ~/ 3) * 2.18,
        () => _platform(load),
      );
    }
  }

  void _platform(List<Plate> load) {
    const w = 2.56;
    const d = 2.0;
    const inset = .62;
    final deck = _part()
      ..box(0, 0, w, d, 0, .08, t.pad)
      ..patch(inset, 0, w - inset, d, .08, t.oak);
    for (var i = 1; i < 4; i++) {
      final x = inset + i * (w - inset * 2) / 4;
      deck.tube([(x, .02, .08), (x, d, .08)], .03, t.deep(t.oak, .2));
    }
    final spot = _spot(Act.lift, w / 2, .62, z: .08);
    _part(mover: spot).barbell(w / 2, 1.24, .5, load);
    _spot(Act.stand, w - .28, .3, z: .08);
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
    for (var i = 0; i < 11; i++) {
      final x = 2.35 + (i ~/ 4) * 1.25;
      final y = 5.8 + (i % 4) * 1.35;
      final even = (i ~/ 4 + i % 4).isEven;
      _floor.patch(x, y, x + 1, y + .66, z, even ? t.accent : t.pad);
      _spot(Act.dance, x + .5, y + .33);
    }
    _at(5.35, 10.75, _punchBag);
    // Speakers on both sides of the mirrors.
    _at(.95, 5.65, _speaker);
    _at(.95, 10.5, _speaker);
  }

  void _speaker() {
    _shadow(0, 0, .35, .4, .6);
    _part()
      ..box(0, 0, .35, .4, 0, .75, t.pad)
      ..wheel(.35, .2, .48, .13, .01, t.frame);
  }

  void _punchBag() {
    final spot = _spot(Act.punch, 0, -.82);
    _shadow(-.18, -.18, .18, .18, 1);
    _part(mover: spot)
      ..tube(const [(0, 0, 1.3), (0, 0, 1.8)], .05, t.steel)
      ..drum(0, 0, .21, .45, 1.35, t.accent, sides: 16);
    _part()
      ..box(.32, -.12, .56, .12, 0, .08, t.frame)
      ..tube(const [(.44, 0, 0), (.44, 0, 1.85), (0, 0, 1.85)], .11, t.frame);
  }

  // -------------------------------------------------------------- recovery

  void _recovery(Rect area) {
    const z = ClubPlan.tile;
    final joint = t.deep(t.coolTile, .12);
    for (var x = area.left + .6; x < area.right - .2; x += .6) {
      _floor.tube(
        [(x, area.top + .05, z), (x, area.bottom - .05, z)],
        .025,
        joint,
      );
    }
    for (var y = area.top + .6; y < area.bottom - .2; y += .6) {
      _floor.tube(
        [(area.left + .05, y, z), (area.right - .05, y, z)],
        .025,
        joint,
      );
    }
    _at(.95, 12.35, _sauna);
    _at(4.9, 13.3, _iceBath);
    for (final (x, color) in [(1.6, t.accent), (3.8, t.pad)]) {
      _floor.patch(x, 15, x + 1.5, 15.66, z, color);
      _spot(Act.stretch, x + .7, 15.3);
    }
    _spot(Act.stand, 4.55, 14.5);
  }

  void _sauna() {
    _shadow(0, 0, 2.3, 2.1, .3);
    final walls = _part()
      ..box(0, 0, 2.3, .12, 0, 1.5, t.cedar)
      ..box(0, 0, .12, 2.1, 0, 1.5, t.cedar);
    for (var i = 1; i < 5; i++) {
      final z = i * .3;
      walls.tube(
        [(2.3, .12, z), (.12, .12, z), (.12, 2.1, z)],
        .025,
        t.deep(t.cedar, .36),
      );
    }
    final bench = t.bright(t.cedar, .14);
    _part()
      ..box(.12, .12, 2.3, .62, 0, .4, bench)
      ..box(.12, .62, .62, 2.1, 0, .4, bench);
    stove = _part()
      ..box(1.75, 1.1, 2.2, 1.55, 0, .45, t.pad)
      ..patch(1.8, 1.15, 2.15, 1.5, .45, Plate.orange.fill);
    for (final (x, y) in const [(.4, 1.5), (.95, .4), (1.75, .4)]) {
      _spot(Act.sit, x, y, z: .4, from: const Offset(1.2, 2.4));
    }
  }

  void _iceBath() {
    _shadow(-.55, -.55, .6, .55, .5);
    final tub = _part()
      ..drum(0, 0, .84, 0, .66, t.chalk, sides: 28)
      ..dot(0, 0, .66, .72, t.deep(t.water, .3))
      ..dot(0, .06, .62, .66, t.water);
    for (final (x, y) in const [(-.4, .25), (.35, -.2), (.2, .4)]) {
      tub.box(x - .1, y - .1, x + .1, y + .1, .6, .68, t.chalk);
    }
    _spot(Act.soak, -.15, -.1, z: .62, from: const Offset(-1.1, .6));
  }

  // --------------------------------------------------------------- lockers

  void _lockers() {
    const h = 1.4;
    const size = .7;
    final line = t.deep(t.locker, .3);
    _shadow(.95, .9, 5.85, 1.4, .8);
    _shadow(.95, 1.4, 1.45, 4.2, .8);
    final row = _part()..box(.95, .9, 5.85, 1.4, 0, h, t.locker);
    for (var i = 1; i <= 7; i++) {
      final x = .95 + i * size;
      row
        ..tube([(x, .9, h), (x, 1.4, h), (x, 1.4, .05)], .03, line)
        ..tube([(x - .2, 1.4, h * .68), (x - .2, 1.4, h * .8)], .05, line)
        ..tube([(x - .2, 1.4, h * .2), (x - .2, 1.4, h * .32)], .05, line);
    }
    row.tube(const [(.95, 1.4, h / 2), (5.85, 1.4, h / 2)], .03, line);
    final side = _part()..box(.95, 1.4, 1.45, 4.2, 0, h, t.locker);
    for (var i = 1; i <= 4; i++) {
      final y = 1.4 + i * size;
      side
        ..tube([(.95, y, h), (1.45, y, h), (1.45, y, .05)], .03, line)
        ..tube([(1.45, y - .5, h * .68), (1.45, y - .5, h * .8)], .05, line)
        ..tube([(1.45, y - .5, h * .2), (1.45, y - .5, h * .32)], .05, line);
    }
    side.tube(const [(1.45, 1.4, h / 2), (1.45, 4.2, h / 2)], .03, line);
    _shadow(2.9, 2.85, 5.1, 3.3, .4);
    _part()
      ..box(3.1, 2.95, 3.25, 3.2, 0, .32, t.frame)
      ..box(4.75, 2.95, 4.9, 3.2, 0, .32, t.frame)
      ..box(2.9, 2.85, 5.1, 3.3, .32, .42, t.oak);
    for (final x in const [3.5, 4.5]) {
      _spot(Act.sit, x, 3.1, z: .42, from: Offset(x, 3.8));
    }
    _spot(Act.stand, 2.9, 1.85);
    _spot(Act.stand, 4.6, 1.85);
    _spot(Act.stand, 2.1, 3.4);
  }

  // ------------------------------------------------------------ front desk

  void _frontDesk() {
    _at(16.95, 13.3, _counter);
    _at(17.35, 14.8, _stool);
    _at(18.2, 14.8, _stool);
    // The entry gate between the lobby and the gym floor.
    for (final x in const [19.72, 20.5]) {
      _shadow(x, 11.65, x + .14, 12.35, .5);
      _part()
        ..box(x, 11.65, x + .14, 12.35, 0, .7, t.frame)
        ..patch(x, 11.65, x + .14, 12.35, .7, t.steel);
    }
    _at(20.2, 15.55, _plant);
    _at(16.85, 12, _plant);
    _spot(Act.stand, 19.2, 14.75);
    _spot(Act.stand, 20.1, 14.4);
    _spot(Act.stand, 18.3, 15.6);
  }

  void _counter() {
    const w = 2.6;
    _shadow(0, .1, w, .75, .9);
    _spot(Act.serve, 1.15, -.35);
    final desk = _part()
      ..box(0, .1, w, .75, 0, .9, t.accent)
      ..box(-.1, 0, w + .1, .85, .9, 1, t.oak);
    for (var i = 1; i < 12; i++) {
      final x = i * w / 12;
      desk.tube([(x, .75, .06), (x, .75, .84)], .03, t.right(t.accent));
    }
    _part()
      ..box(1.65, .2, 2.2, .3, 1.06, 1.5, t.pad)
      ..box(1.87, .25, 1.97, .4, 1, 1.08, t.pad);
  }

  void _stool() {
    _shadow(-.2, -.2, .2, .2, .5);
    _part()
      ..tube(const [(0, 0, 0), (0, 0, .5)], .1, t.steel)
      ..drum(0, 0, .24, .48, .58, t.pad, sides: 14);
    _spot(Act.sit, 0, 0, z: .58, from: const Offset(0, .6));
  }

  void _plant() {
    _shadow(-.25, -.25, .25, .25, .8);
    final dark = t.deep(t.leaf, .2);
    _part()
      ..drum(0, 0, .24, 0, .4, t.chalk, sides: 14)
      ..tube(const [(0, 0, .4), (-.28, .1, .95)], .17, dark)
      ..tube(const [(0, 0, .4), (.28, -.1, .95)], .17, dark)
      ..tube(const [(0, 0, .4), (.05, .2, 1.15)], .18, t.leaf)
      ..tube(const [(0, 0, .4), (-.05, -.15, 1.2)], .18, t.bright(t.leaf, .1));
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
  final Offset left = _leftSide,
  final Offset right = _rightSide,

  /// 0 keeps the arms in, 1 shows them.
  final double arms = 0,

  /// How far the equipment has moved, in picture units.
  final Offset load = Offset.zero,

  /// Where the person is, compared with the spot. In world units.
  final Offset drift = Offset.zero,

  /// Holds a dumbbell in each hand.
  final bool dumbbells = false,
}) {
  static const _leftSide = Offset(-.34, -.55);
  static const _rightSide = Offset(.34, -.55);

  /// Both hands on a bar along x with its middle at [bar].
  Stance._onBar(
    Offset bar,
    double grip, {
    double lean = 0,
    double tall = 1,
    Offset load = Offset.zero,
  }) : this(
         lean: lean,
         tall: tall,
         left: bar + Offset(-grip, -grip / 2),
         right: bar + Offset(grip, grip / 2),
         arms: 1,
         load: load,
       );

  /// The stance of [act] after [t] seconds. [beat] counts the music in the
  /// studio, which everybody shares.
  factory Stance.of(Act act, double t, double beat) => switch (act) {
    Act.stand => Stance(
      lean: .035 * math.sin(t * 1.5),
      tall: 1 + .012 * math.sin(t * 2.7),
    ),
    Act.sit => Stance(tall: .8, lean: .04 * math.sin(t * .9)),
    Act.serve => _serve(t),
    Act.run => _run(math.sin(t * 2.7 * math.pi)),
    Act.ride => _ride(math.sin(t * 2.8 * math.pi)),
    Act.row => _row(t),
    Act.lift => _lift(t),
    Act.squat => _squat(t),
    Act.press => _press(t),
    Act.curl => _curl(.5 - .5 * math.cos(t * 2 * math.pi / 2.2)),
    Act.pull => _pull(t),
    Act.push => _push(t),
    Act.dance => _dance(beat),
    Act.punch => _punch(t % 2.4),
    Act.stretch => _stretch(math.sin(t * 1.1)),
    Act.soak => Stance(
      hop: -.62 + .02 * math.sin(t * 1.8),
      lean: .05 * math.sin(t * .8),
    ),
  };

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

  /// The same stance [height] above the floor and squashed to [squash].
  Stance dropped(double height, double squash) => Stance(
    hop: hop + height,
    lean: lean,
    tall: tall * squash,
    left: left,
    right: right,
    arms: arms,
    dumbbells: dumbbells,
  );

  /// Types, and looks up at whoever comes in.
  static Stance _serve(double t) {
    final look = _cycle(t, const [(0, 0), (4, 0), (4.5, 1), (6.5, 1), (7, 0)]);
    return Stance(
      lean: .09 * look + .02 * math.sin(t * 7) * (1 - look),
      tall: .97 + .03 * look,
    );
  }

  /// [step] swings between -1 and 1.
  static Stance _run(double step) => Stance(
    hop: .15 * step.abs(),
    lean: .11,
    tall: .95 + .05 * step.abs(),
    left: Offset(-.4, -.74 + .14 * step),
    right: Offset(.46, -.74 - .14 * step),
    arms: 1,
  );

  static Stance _ride(double push) => Stance(
    tall: .86 + .015 * push,
    lean: .16 + .05 * push,
    left: const Offset(.42, -1.02),
    right: const Offset(.88, -.8),
    arms: 1,
  );

  static Stance _row(double t) {
    final pull = _cycle(t, const [(0, 0), (.7, 1), (.95, 1), (2.3, 0)]);
    const near = Offset(-.34, -.72);
    const far = Offset(-.86, -.95);
    final hands = Offset.lerp(far, near, pull)!;
    return Stance(
      tall: .78,
      lean: -.26 + .56 * pull,
      left: hands + const Offset(-.1, .05),
      right: hands + const Offset(.1, -.05),
      arms: 1,
      drift: Offset(-.5 + .85 * pull, 0),
    );
  }

  /// Two deadlifts, then a clean and jerk.
  static Stance _lift(double t) {
    final p = t % 10.4;
    final double bar;
    final double tall;
    if (p < 5.4) {
      bar = _cycle(p, const [
        (0, 0),
        (.35, 0),
        (.95, .55),
        (1.35, .55),
        (1.68, 0),
        (1.78, .05),
        (1.88, 0),
        (2.7, 0),
      ]);
      tall = .76 + .24 * (bar / .55);
    } else {
      // Floor, shoulders, a dip, overhead, and dropped with a bounce.
      bar = _keys(p - 5.4, const [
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
      tall = _keys(p - 5.4, const [
        (.35, .76),
        (.8, 1),
        (1.5, 1),
        (1.68, .88),
        (1.9, 1),
        (4.3, 1),
        (4.9, .76),
      ]);
    }
    // The bar swings in toward the body on its way up.
    final near = _ease(bar / .9) * .36;
    final load = Offset(near, -near / 2 - bar * Iso.rise);
    if (p > 8.6 && p < 9.9) return Stance(tall: tall, load: load);
    return Stance(
      tall: tall,
      left: const Offset(-.84, -.43) + load,
      right: const Offset(-.12, -.07) + load,
      arms: 1,
      load: load,
    );
  }

  static Stance _squat(double t) {
    final down = _cycle(t, const [
      (0, 0),
      (.4, 0),
      (1.15, 1),
      (1.3, 1),
      (1.85, 0),
      (2.5, 0),
    ]);
    final load = Offset(0, .36 * down);
    return Stance._onBar(
      const Offset(.11, -1.11) + load,
      .5,
      tall: 1 - .31 * down,
      load: load,
    );
  }

  /// Takes the bar off its hooks once, then presses.
  static Stance _press(double t) {
    final out = _ease(t / .5);
    final up = _cycle(t, const [(0, 1), (.9, 0), (1.05, 0), (1.6, 1), (2, 1)]);
    final load = Offset(-.34, .29 - .43 * up) * out;
    return Stance._onBar(
      const Offset(1.3, -1.25) + load,
      .32,
      lean: 1.107,
      tall: .9,
      load: load,
    );
  }

  static Stance _curl(double up) => Stance(
    lean: .03 - .06 * up,
    left: Offset(-.42, -.5 - .5 * up),
    right: Offset(.42, -1 + .5 * up),
    arms: 1,
    dumbbells: true,
  );

  static Stance _pull(double t) {
    final down = _cycle(t, const [
      (0, 0),
      (.3, 0),
      (.9, 1),
      (1.2, 1),
      (2.3, 0),
    ]);
    const high = Offset(.3, -1.92);
    const low = Offset(.12, -1.16);
    return Stance._onBar(
      Offset.lerp(high, low, down)!,
      .42,
      tall: .84,
      lean: -.05 * down,
      load: Offset(0, -.6 * down),
    );
  }

  static Stance _push(double t) {
    final out = _cycle(t, const [(0, 0), (.3, 0), (.9, 1), (1.1, 1), (2.1, 0)]);
    const near = Offset(.2, -.82);
    const far = Offset(.62, -1);
    return Stance._onBar(
      Offset.lerp(near, far, out)!,
      .34,
      tall: .8,
      lean: .05 * out,
      load: Offset(0, -.45 * out),
    );
  }

  /// The class: jumping jacks, squats and side steps, eight beats of each.
  static Stance _dance(double beat) {
    final p = beat % 1;
    final up = .5 - .5 * math.cos(p * 2 * math.pi);
    switch ((beat / 8).floor() % 3) {
      case 0:
        final reach = Offset.fromDirection(math.pi / 2 - .5 - 2.1 * up, .8);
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
    double jab(double at) => _keys(t, [(at, 0), (at + .1, 1), (at + .3, 0)]);
    final a = jab(.3) + jab(1.1);
    final b = jab(.7);
    final swing = _keys(t, const [
      (.4, 0),
      (.52, 1),
      (.8, .35),
      (.92, .9),
      (1.2, .3),
      (1.3, .9),
      (1.7, -.3),
      (2, .12),
      (2.4, 0),
    ]);
    return Stance(
      hop: .04 * math.sin(t * 5 * math.pi / 1.2).abs(),
      lean: -.05 - .07 * (a + b),
      left: Offset.lerp(const Offset(-.4, -.88), const Offset(-.8, -.62), a)!,
      right: Offset.lerp(const Offset(.02, -.9), const Offset(-.62, -.56), b)!,
      arms: 1,
      load: Offset(-.12 * swing, .06 * swing),
    );
  }

  static Stance _stretch(double side) => Stance(
    lean: .22 * side,
    left: Offset(-.62 + .52 * side, -1.7 - .12 * side),
    right: Offset(.62 + .52 * side, -1.7 + .12 * side),
    arms: 1,
  );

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
  static double _cycle(double t, List<(double, double)> keys) =>
      _keys(t % keys.last.$1, keys);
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
      _zones[i] = _edge.contains(p) ? zone?.index ?? _corridor : _solid;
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

  /// Beyond this are the walls and the rim of the slab.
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

  /// Is set down from above instead of walking in.
  final bool drops;

  /// Seconds until they show up, and since they did.
  double wait;
  double age = 0;

  Offset at;

  /// Where they are, or where they are going.
  Spot? spot;
  Spot? _last;
  bool leaving = false;
  Stance stance = const Stance();

  /// What is left of the walk.
  List<Offset> _route = const [];
  double _pace = 0;
  double _topPace = 0;

  /// Distance walked, which drives the steps.
  double _stride = 0;

  /// How far they have stepped to their right to let someone pass, 0 to 1.
  double _aside = 0;

  /// Seconds at this spot, and seconds to go.
  double _since = 0;
  double _stay = 0;

  /// The stance they are changing from, and how far along that is.
  Stance _before = const Stance();
  double _blend = 1;
  double _fade = 1;

  static const _fallTime = .24;

  bool get visible => wait <= 0;
  bool get walking => _route.isNotEmpty;

  /// Where a new walk starts: beside the equipment, or on the way.
  Offset get _start => walking ? at : spot?.from ?? at;

  /// 0 to 1 while they come and go.
  double get presence {
    final come = math.min(1.0, age / (drops ? .1 : .3));
    if (!leaving) return come;
    if (!walking) return _fade;
    // They fade on the doorstep.
    final left = _route.length > 1 ? 1.0 : (_route.first - at).distance;
    return math.min(come, left);
  }

  /// Height above the floor while being set down.
  double get drop {
    final t = age / _fallTime;
    return drops && t < 1 ? 1.9 * (1 - t * t) : 0;
  }

  /// Body height after the landing: a short squash.
  double get squash {
    final t = age - _fallTime;
    if (!drops || t < 0 || t > .6) return 1;
    return 1 - .3 * math.exp(-9 * t) * math.cos(22 * t);
  }

  void _setOff(List<Offset> route, double pace) {
    _route = route;
    _topPace = pace;
    _change();
  }

  void _change() {
    _before = stance;
    _blend = 0;
  }

  void _pose(Stance next, double dt) {
    _blend = math.min(1, _blend + dt / .25);
    stance = Stance.lerp(_before, next, _ease(_blend));
  }

  /// The direction they are walking in.
  Offset get _heading {
    final way = walking ? _route.first - at : Offset.zero;
    return way.distance < .01 ? Offset.zero : way / way.distance;
  }

  /// Steps aside in a corridor when one of [others] is close ahead.
  void _giveWay(List<Walker> others, double dt) {
    final ahead = _heading;
    final met =
        ClubPlan.zoneAt(at) == null &&
        others.any((o) {
          final gap = o.at - at;
          return !identical(o, this) &&
              o.visible &&
              gap.distanceSquared < .8 &&
              gap.dx * ahead.dx + gap.dy * ahead.dy > 0;
        });
    _aside += ((met ? 1 : 0) - _aside) * (1 - math.exp(-dt * 7));
  }

  void _walk(double dt) {
    // Slows down for the last step.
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
    _pose(
      Stance(
        hop: .1 * swing.abs(),
        lean: .1 * swing,
        drift: Offset(-_heading.dy, _heading.dx) * (_aside * .3),
      ),
      dt,
    );
    if (!walking) {
      _pace = 0;
      _since = 0;
      _change();
    }
  }
}

/// Everybody in the club: who they are, where they go and what they do there.
class Crowd {
  Crowd(this._spots, this._grid);

  final List<Spot> _spots;
  final WalkGrid _grid;

  /// Seeded, so that the club always comes to life in the same way.
  final _rng = math.Random(11);
  final List<Walker> walkers = [];
  late final List<Walker?> _holders = List.filled(_spots.length, null);

  /// How far the equipment at each spot has moved, in picture units.
  late final List<Offset> loads = List.filled(_spots.length, Offset.zero);

  /// Walking speeds: between sets, and to get somewhere.
  static const _stroll = 1.5;
  static const _hurry = 3.2;

  /// The beat on which the class freezes when nobody moves.
  static const _heldBeat = .35;

  /// Brings the number of people per zone in line with [counts].
  ///
  /// People who are needed somewhere else walk there, others come and go by the
  /// door. With [arrival] nobody walks: new people are set down where they train
  /// after that many seconds, and the others fade away.
  void match(
    Map<Zone, int> counts, {
    double Function(Zone zone, int index)? arrival,
  }) {
    final spare = <Walker>[];
    final missing = <(Zone, int)>[];
    for (final zone in Zone.values) {
      final here = [
        for (final w in walkers)
          if (w.zone == zone && !w.leaving) w,
      ];
      // One spot stays free, so that there is always somewhere to go.
      final room = _spots.where((s) => s.zone == zone).length - 1;
      final wanted = (counts[zone] ?? 0).clamp(0, room);
      for (var i = here.length; i < wanted; i++) {
        missing.add((zone, i - here.length));
      }
      spare.addAll(here.skip(wanted));
    }
    if (arrival != null) {
      spare.forEach(_vanish);
      for (final (zone, index) in missing) {
        _setDown(zone, arrival(zone, index));
      }
      return;
    }
    final moving = math.min(spare.length, missing.length);
    for (var i = 0; i < moving; i++) {
      spare[i].zone = missing[i].$1;
      _send(spare[i], _choose(missing[i].$1)!, _hurry);
    }
    spare.skip(moving).forEach(_leave);
    for (final (i, (zone, _)) in missing.skip(moving).indexed) {
      final w = _newcomer(zone, ClubPlan.outside, wait: i * .42);
      _send(w, _choose(zone)!, _hurry);
    }
  }

  Walker _newcomer(
    Zone zone,
    Offset at, {
    double wait = 0,
    bool drops = false,
  }) {
    final w = Walker(
      zone: zone,
      // Two out of five, evenly mixed.
      accent: const [1, 4].contains(walkers.length % 5),
      tempo: .88 + _rng.nextDouble() * .24,
      lane: const Offset(1, 1) * (_rng.nextDouble() * .4 - .2),
      at: at,
      wait: wait,
      drops: drops,
    );
    walkers.add(w);
    return w;
  }

  /// Puts someone down in the middle of what they are doing.
  void _setDown(Zone zone, double wait) {
    final spot = _choose(zone)!;
    final w = _newcomer(zone, spot.at, wait: wait, drops: true);
    _hold(w, spot);
    w
      .._since = _rng.nextDouble() * 9
      .._stay *= .25 + .75 * _rng.nextDouble()
      .._change();
  }

  /// Gives [spot] to [w], and back what they had.
  void _hold(Walker w, Spot spot) {
    _release(w);
    _holders[spot.id] = w;
    w
      ..spot = spot
      .._stay = _time(spot.act);
  }

  void _release(Walker w) {
    final spot = w.spot;
    if (spot == null) return;
    _holders[spot.id] = null;
    w
      .._last = spot
      ..spot = null;
  }

  /// Seconds until someone has had enough of [act].
  double _time(Act act) =>
      act.least + _rng.nextDouble() * (act.most - act.least);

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

  void _send(Walker w, Spot to, double pace) {
    // In through the door and the gate, or off the equipment.
    final first = w.at.dx > ClubPlan.width
        ? [ClubPlan.lobby, if (to.zone != Zone.frontDesk) ClubPlan.gate]
        : [w._start];
    _hold(w, to);
    w._setOff([
      ...first,
      ..._way(w, first.last, to.from),
      if (to.at != to.from) to.at,
    ], pace);
  }

  void _leave(Walker w) {
    if (!w.visible) return _vanish(w);
    final start = w._start;
    final gate = [if (w.zone != Zone.frontDesk) ClubPlan.gate, ClubPlan.lobby];
    _release(w);
    w
      ..leaving = true
      .._setOff([
        start,
        ..._way(w, start, gate.first),
        ...gate.skip(1),
        ClubPlan.outside,
      ], _hurry);
  }

  void _vanish(Walker w) {
    _release(w);
    w
      ..leaving = true
      .._route = const [];
    if (!w.visible) walkers.remove(w);
  }

  /// The route of [w], shifted to their lane except at the end.
  List<Offset> _way(Walker w, Offset from, Offset to) {
    final way = _grid.route(from, to);
    for (var i = 0; i < way.length - 1; i++) {
      way[i] += w.lane;
    }
    return way;
  }

  /// Moves everybody on by [dt] seconds. [beat] counts the music in the studio.
  /// Without it people finish what they started and then hold their pose.
  void tick(double dt, {double? beat}) {
    for (final w in [...walkers]) {
      if (w.wait > 0) {
        w.wait -= dt;
        continue;
      }
      w.age += dt;
      if (w.walking) {
        w
          .._giveWay(walkers, dt)
          .._walk(dt);
        if (w.leaving && !w.walking) walkers.remove(w);
      } else if (w.leaving) {
        w._fade -= dt / .2;
        if (w._fade <= 0) walkers.remove(w);
      } else if (w.drop == 0) {
        _train(w, dt, beat);
      }
    }
    for (final (i, w) in _holders.indexed) {
      if (w == null || w.walking) loads[i] *= math.exp(-dt * 12);
    }
  }

  void _train(Walker w, double dt, double? beat) {
    final spot = w.spot!;
    if (beat != null) {
      w
        .._since += dt * w.tempo
        .._stay -= dt;
    }
    w._pose(_stanceAt(spot, w, beat), dt);
    loads[spot.id] = w.stance.load;
    // Nobody walks off in the middle of a rep.
    if (beat == null || w._stay > 0 || w.stance.load.distance > .03) return;
    // After a set people step aside, then look for the next thing.
    final rest = spot.act != Act.stand && _rng.nextDouble() < .7;
    final next = _choose(w.zone, rest: rest);
    if (next == null) {
      w._stay = _time(Act.stand);
    } else {
      _send(w, next, _stroll);
    }
  }

  /// The class starts at the front of the room and rolls to the back.
  Stance _stanceAt(Spot spot, Walker w, double? beat) =>
      Stance.of(spot.act, w._since, (beat ?? _heldBeat) - spot.at.dx * .05);

  /// Puts everybody where they are going.
  void settle() {
    walkers.removeWhere((w) => w.leaving);
    for (final w in walkers) {
      final spot = w.spot!;
      w
        ..wait = 0
        ..age = math.max(w.age, 9)
        ..at = spot.at
        ..stance = _stanceAt(spot, w, null)
        .._route = const []
        .._blend = 1;
      loads[spot.id] = w.stance.load;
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
    : crowd = Crowd(_model.spots, _model.grid),
      _art = PawnArt(_model.tones) {
    crowd.match(people, arrival: (zone, i) => _landing(zone) + .12 + i * .035);
  }

  FloorModel _model;
  PawnArt _art;
  final Crowd crowd;

  /// People hold their pose.
  bool still;

  double _clock = 0;
  Zone? _selected;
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
    _art = PawnArt(model.tones);
    notifyListeners();
  }

  /// Lifts [zone] and dims the rest. Null puts everything back.
  void select(Zone? zone) => _selected = zone;

  /// The building has to stand before something is lifted out of it.
  void _aim() {
    final zone = _clock < _landing(_order.last) + .1 ? null : _selected;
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

  /// Brings the number of people per zone in line with [counts].
  void match(Map<Zone, int> counts) {
    if (still) {
      crowd.match(counts, arrival: (_, i) => i * .05);
    } else {
      crowd.match(counts);
    }
  }

  /// Jumps to the end of everything that is moving.
  void finish() {
    _clock = math.max(_clock, built + 2);
    _aim();
    for (final s in [..._lifts.values, ..._presses.values, _focus, _door]) {
      s.finish();
    }
    crowd.settle();
    notifyListeners();
  }

  /// Whether only people are moving, not the building.
  bool get calm =>
      _clock > built + 1 &&
      _focus.value == (_selected == null ? 0 : 1) &&
      _focus.resting &&
      _lifts.values.every((s) => s.resting) &&
      _presses.values.every((s) => s.resting);

  /// Whether nothing would change in the next frame.
  bool get resting =>
      still &&
      calm &&
      _door.resting &&
      crowd.walkers.every(
        (w) => w.visible && w.age > 1 && !w.walking && !w.leaving,
      );

  void tick(double dt) {
    _clock += dt;
    _aim();
    for (final s in _lifts.values) {
      s.step(dt);
    }
    for (final s in _presses.values) {
      s.step(dt);
    }
    _focus.step(dt);
    crowd.tick(dt, beat: still ? null : _clock * 1.15);
    final near = crowd.walkers.any(
      (w) => w.visible && w.walking && (w.at - ClubPlan.door).distance < 1.7,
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

  /// Things fade in at the top of their fall.
  static double _shown(double since) =>
      ((since + _fallTime) / (_fallTime * .55)).clamp(0.0, 1.0);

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

  /// The point over [zone] where its marker floats.
  Offset above(Zone zone) {
    // The count of the strength floor hangs over its left half.
    final c = zone == Zone.strength
        ? const Offset(12.6, 8)
        : ClubPlan.areas[zone]!.center;
    return Iso.at(c.dx, c.dy, ClubPlan.tile + 1.9 + _heightOf(zone)) + sway;
  }

  // --------------------------------------------------------------- drawing

  /// Draws everything in picture units. [density] is the number of screen pixels
  /// per unit.
  void paint(Canvas canvas, double density) {
    final atlas = _model.atlas(density);
    final people = _cast();
    canvas.save();
    canvas.translate(0, sway.dy);
    _stampShell(canvas, atlas);
    atlas.flush(canvas);
    for (final zone in Zone.values) {
      final lift = focusOf(zone);
      if (lift > 0) {
        _model.zones[zone]!.pit.paint(canvas, alpha: math.min(1, lift * 3));
      }
    }
    var next = 0;
    for (var i = 0; i <= _model.pieces.length; i++) {
      if (next < people.length && people[next].slot == i) atlas.flush(canvas);
      for (; next < people.length && people[next].slot == i; next++) {
        _paintPerson(canvas, people[next]);
      }
      if (i < _model.pieces.length) _stampPiece(canvas, atlas, i);
    }
    atlas.flush(canvas);
    canvas.restore();
  }

  void _stampShell(Canvas canvas, PieceAtlas atlas) {
    for (var i = 0; i < _model.shell.length; i++) {
      // The slab rises into place, then the walls come down on it.
      final since = _clock - _fallTime - i * .07;
      if (since < -_fallTime) continue;
      final height = i == 0
          ? -1.6 * (1 - Mass.kg15.at(_clock))
          : _fall(since, 2.6);
      atlas.stamp(
        canvas,
        i,
        Offset(0, -height * Iso.rise),
        dim: dimOf(null),
        alpha: _shown(since),
      );
    }
  }

  void _stampPiece(Canvas canvas, PieceAtlas atlas, int index) {
    final p = _model.pieces[index];
    final zone = p.zone;
    final since = _clock - _landing(zone ?? _order.last);
    if (since < -_fallTime) return;
    final parts = _model.zones[zone];
    final isFloor = identical(p, parts?.floor);
    final height =
        (zone == null ? _fall(since, 3.4) : _heightOf(zone)) +
        (isFloor ? 0 : _hop(index, since));
    final load = p.mover == null ? Offset.zero : crowd.loads[p.mover!];
    final shift = load - Offset(0, height * Iso.rise);
    final dim = dimOf(zone ?? p.near);
    final alpha = _shown(since);
    atlas.stamp(
      canvas,
      _model.shell.length + index,
      shift,
      dim: dim,
      alpha: alpha,
    );
    if (isFloor && focusOf(zone!) > 0) {
      atlas.flush(canvas);
      canvas.save();
      canvas.translate(shift.dx, shift.dy);
      parts!.rim.paint(canvas, alpha: focusOf(zone));
      canvas.restore();
    } else if (identical(p, _model.door)) {
      atlas.flush(canvas);
      _paintDoor(canvas, shift, dim, alpha);
    } else if (identical(p, _model.stove) && !still) {
      atlas.flush(canvas);
      // It starts to steam once the sauna stands.
      _paintSteam(
        canvas,
        p.bounds,
        shift,
        clampDouble(since, 0, 1) * (1 - dim * .8),
      );
    }
  }

  /// Two panes of glass that part when someone comes near.
  void _paintDoor(Canvas canvas, Offset shift, double dim, double alpha) {
    const half = ClubPlan.doorWidth / 2;
    final width = half * (1 - .84 * _door.value.clamp(0.0, 1.0));
    final glass = _model.tones.faded(_model.tones.glass, dim);
    for (final side in const [-1, 1]) {
      Offset at(double y, double z) =>
          shift + Iso.at(ClubPlan.width - .08, ClubPlan.door.dy + side * y, z);
      canvas.drawPath(
        Path()..addPolygon([
          at(half, 0),
          at(half - width, 0),
          at(half - width, 1.7),
          at(half, 1.7),
        ], true),
        Paint()..color = glass.withValues(alpha: .5 * alpha),
      );
      canvas.drawLine(
        at(half - width, 0),
        at(half - width, 1.7),
        Paint()
          ..color = glass.withValues(alpha: alpha)
          ..strokeWidth = .07,
      );
    }
  }

  /// Three soft puffs that rise from the hot stones, one after another.
  void _paintSteam(Canvas canvas, Block stones, Offset shift, double alpha) {
    for (var i = 0; i < 3; i++) {
      final t = (_clock / 3.4 + i / 3) % 1;
      final drift = .14 * math.sin(t * 5 + i * 2);
      final at =
          shift +
          Iso.at(
            (stones.x0 + stones.x1) / 2 + drift,
            (stones.y0 + stones.y1) / 2 - drift,
            stones.z1 + .1 + 1.6 * t,
          );
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..scale(.3 + .5 * t)
        ..drawCircle(
          Offset.zero,
          1,
          _steam
            ..color = _white.withValues(
              alpha: .5 * math.sin(t * math.pi) * alpha,
            ),
        )
        ..restore();
    }
  }

  static final _steam = Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      1,
      const [Color(0xB3FFFFFF), Color(0x4DFFFFFF), Color(0x00FFFFFF)],
      const [0, .5, 1],
    );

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
            cast[i].bounds.isCoveredBy(cast[j].bounds)) {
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
    final on = ClubPlan.zoneAt(at);
    var z = 0.0;
    var lift = 0.0;
    if (on != null) {
      // Steps up over the edge of a zone.
      final area = ClubPlan.areas[on]!;
      final edge = math.min(
        math.min(at.dx - area.left, area.right - at.dx),
        math.min(at.dy - area.top, area.bottom - at.dy),
      );
      final step = _ease(edge / .3);
      z = ClubPlan.tile * step;
      lift = _heightOf(on) * step;
    }
    for (final spot in [?w.spot, ?w._last]) {
      // Climbs on and off the equipment.
      final reach = math.max((spot.from - spot.at).distance, .4);
      final near = 1 - (w.at - spot.at).distance / reach;
      z = math.max(z, z + (spot.z - z) * _ease(near));
    }
    final lying = !w.walking && (w.spot?.act.lying ?? false);
    final bounds = lying
        ? Block(at.dx - .2, at.dy - 1.4, z, at.dx + .2, at.dy, z + .4)
        : Block(
            at.dx - .18,
            at.dy - .18,
            z,
            at.dx + .18,
            at.dy + .18,
            z + PawnArt.height,
          );
    final slot = _model.pieces.indexWhere((p) => bounds.isCoveredBy(p.bounds));
    return _Cue(
      w,
      bounds,
      slot < 0 ? _model.pieces.length : slot,
      Iso.at(at.dx, at.dy, z + lift),
      on,
    );
  }

  void _paintPerson(Canvas canvas, _Cue cue) {
    final w = cue.walker;
    _art.paint(
      canvas,
      cue.feet,
      w.drops && w.age < 1 ? w.stance.dropped(w.drop, w.squash) : w.stance,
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
