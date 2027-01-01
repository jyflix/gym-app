import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';

import '../../domain/zone.dart';
import '../haptics.dart';
import '../motion/springs.dart';
import '../theme/palette.dart';
import '../theme/plates.dart';
import '../theme/type.dart';
import 'floor_map_scene.dart';

/// The club in miniature: a model of the building with tiny people in it, so
/// you can see at a glance how busy each zone is.
///
/// People train, wander and rest. When a count in [people] changes they walk in
/// or out through the door. Tap a zone to lift it out of the building.
class FloorMap extends StatefulWidget {
  const FloorMap({
    super.key,
    required this.people,
    this.height = 260,
    this.selected,
    this.onTap,
    this.alerts = const {},
    this.onFloor = true,
    this.live = true,
    this.showLabels = true,
  });

  /// How many people are in each zone.
  final Map<Zone, int> people;
  final double height;

  /// The zone that is lifted up and named. The rest dims.
  final Zone? selected;
  final ValueChanged<Zone>? onTap;

  /// Number of problems per zone.
  final Map<Zone, int> alerts;

  /// Colours for the dark floor, or for a card.
  final bool onFloor;

  /// Whether people move. They stand still when it is false.
  final bool live;

  /// Shows the count of every zone, and the name of the selected one.
  final bool showLabels;

  /// How full [zone] feels with this many [people] in it, in one or two words.
  static String crowdWord(Zone zone, int people) {
    final full = switch (zone) {
      Zone.frontDesk => 8,
      Zone.platforms => 12,
      Zone.strength => 16,
      Zone.machines => 14,
      Zone.cardio => 18,
      Zone.studio => 16,
      Zone.recovery => 8,
      Zone.lockers => 12,
    };
    return switch (people / full) {
      0 => 'empty',
      < .4 => 'quiet',
      < .75 => 'busy',
      < 1 => 'very busy',
      _ => 'full',
    };
  }

  @override
  State<FloorMap> createState() => _FloorMapState();
}

class _FloorMapState extends State<FloorMap>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  FloorScene? _scene;
  final MapTags _tags = MapTags();

  /// What the scene shows now. Maps from outside may be changed in place.
  Map<Zone, int> _people = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(FloorMap old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final k = context.k;
    final reduced = Motion.reduced(context);
    final model = FloorModel.of(k.plate, k.brightness, onFloor: widget.onFloor);
    final still = reduced || !widget.live;
    final scene = _scene ??= FloorScene(
      model,
      _people = Map.of(widget.people),
      still: still,
    );
    scene
      ..model = model
      ..still = still
      ..select(widget.selected);
    if (!mapEquals(_people, widget.people)) {
      _people = Map.of(widget.people);
      scene.people(_people);
    }
    _tags.update(
      people: widget.showLabels ? _people : const {},
      alerts: widget.alerts,
      selected: widget.selected,
      named: widget.showLabels,
      style: TagStyle.of(
        k,
        onFloor: widget.onFloor,
        scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
      ),
    );
    if (reduced) {
      _ticker.stop();
      _tags.finish();
      scene.finish();
    } else if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final scene = _scene!;
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .05);
    _last = now;
    _tags.tick(dt, built: scene.clock - FloorScene.built);
    scene.tick(dt);
    if (scene.resting && _tags.resting) _ticker.stop();
  }

  void _press(Zone? zone) {
    _scene!.press(zone);
    if (Motion.reduced(context) || _ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tap(Zone zone) {
    Haptics.fire(Haptic.select);
    widget.onTap?.call(zone);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _tags.dispose();
    _scene?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onTap = widget.onTap == null ? null : _tap;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, box) {
          final fit = MapFit(box.biggest, tags: widget.showLabels);
          final map = RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _FloorMapPainter(
                scene: _scene!,
                tags: _tags,
                fit: fit,
                labels: {for (final zone in Zone.values) zone: _describe(zone)},
                selected: widget.selected,
                onTap: onTap,
              ),
            ),
          );
          if (onTap == null) return map;
          Zone? at(Offset p) =>
              _tags.at(p) ?? fit.zoneAt(p, lifted: widget.selected);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _press(at(d.localPosition)),
            onTapCancel: () => _press(null),
            onTapUp: (d) {
              _press(null);
              final zone = at(d.localPosition);
              if (zone != null) _tap(zone);
            },
            child: map,
          );
        },
      ),
    );
  }

  String _describe(Zone zone) {
    final people = widget.people[zone] ?? 0;
    final alerts = widget.alerts[zone] ?? 0;
    return [
      zone.label,
      if (people > 0) '$people ${people == 1 ? 'person' : 'people'}',
      FloorMap.crowdWord(zone, people),
      if (alerts > 0) '$alerts ${alerts == 1 ? 'problem' : 'problems'}',
    ].join(', ');
  }
}

/// Places the model inside a box.
class MapFit {
  MapFit(this.size, {required bool tags}) {
    const width = ClubPlan.width + ClubPlan.depth + .3;
    final room = tags ? 26.0 : 4.0;
    scale = math.min(
      size.width / width,
      math.max(1, size.height - room) / (_bottom - _top),
    );
    final spare = size.height - (_bottom - _top) * scale;
    origin = Offset(
      (size.width - (ClubPlan.width - ClubPlan.depth) * scale) / 2,
      math.max(spare * .62, math.min(room, spare)) - _top * scale,
    );
  }

  static const _top = -ClubPlan.wallHeight * Iso.rise;
  static const _bottom =
      (ClubPlan.width + ClubPlan.depth) / 2 + ClubPlan.slab * Iso.rise;

  final Size size;
  late final double scale;

  /// Where the back corner of the building is.
  late final Offset origin;

  Offset toScreen(Offset p) => origin + p * scale;

  /// The zone under a finger at [p]. Corridors belong to the zone next to them.
  Zone? zoneAt(Offset p, {Zone? lifted}) {
    final picture = (p - origin) / scale;
    if (lifted != null) {
      final up = Iso.floor(picture, ClubPlan.tile + FloorScene.liftHeight);
      if (ClubPlan.areas[lifted]!.contains(up)) return lifted;
    }
    final floor = Iso.floor(picture, ClubPlan.tile);
    Zone? best;
    var gap = 1.2;
    for (final MapEntry(key: zone, value: area) in ClubPlan.areas.entries) {
      final dx = math.max(
        math.max(area.left - floor.dx, floor.dx - area.right),
        0.0,
      );
      final dy = math.max(
        math.max(area.top - floor.dy, floor.dy - area.bottom),
        0.0,
      );
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < gap) {
        gap = d;
        best = zone;
      }
    }
    return best;
  }

  /// The box around the floor of [zone].
  Rect rectOf(Zone zone) {
    final a = ClubPlan.areas[zone]!;
    return Rect.fromPoints(
      toScreen(
        Offset(a.left - a.bottom, (a.left + a.top) / 2 - Iso.rise * 1.2),
      ),
      toScreen(Offset(a.right - a.top, (a.right + a.bottom) / 2)),
    );
  }
}

class _FloorMapPainter extends CustomPainter {
  _FloorMapPainter({
    required this.scene,
    required this.tags,
    required this.fit,
    required this.labels,
    required this.selected,
    required this.onTap,
  }) : super(repaint: scene);

  final FloorScene scene;
  final MapTags tags;
  final MapFit fit;
  final Map<Zone, String> labels;
  final Zone? selected;
  final ValueChanged<Zone>? onTap;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(fit.origin.dx, fit.origin.dy);
    canvas.scale(fit.scale);
    scene.paint(canvas);
    canvas.restore();
    tags.paint(canvas, fit, scene);
  }

  @override
  bool shouldRepaint(_FloorMapPainter old) =>
      old.scene != scene ||
      old.fit.size != fit.size ||
      old.selected != selected;

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (final zone in Zone.values)
          CustomPainterSemantics(
            key: ValueKey(zone),
            rect: fit.rectOf(zone),
            properties: SemanticsProperties(
              label: labels[zone],
              textDirection: TextDirection.ltr,
              button: onTap != null,
              selected: zone == selected,
              onTap: onTap == null ? null : () => onTap!(zone),
            ),
          ),
      ];

  @override
  bool shouldRebuildSemantics(_FloorMapPainter old) =>
      old.fit.size != fit.size ||
      old.selected != selected ||
      (old.onTap == null) != (onTap == null) ||
      !mapEquals(old.labels, labels);
}

/// Colours and type of the tags.
@immutable
class TagStyle {
  const TagStyle({
    required this.quiet,
    required this.onQuiet,
    required this.loud,
    required this.onLoud,
    required this.ground,
    required this.scaler,
  });

  factory TagStyle.of(
    KPalette k, {
    required bool onFloor,
    required TextScaler scaler,
  }) => TagStyle(
    quiet: onFloor
        ? k.floorRaised
        : k.isDark
        ? k.raised
        : k.sunken,
    onQuiet: onFloor ? k.onFloor : k.ink,
    loud: onFloor && k.plate == Plate.white ? k.onFloor : k.accent,
    onLoud: onFloor && k.plate == Plate.white ? k.floor : k.onAccent,
    ground: onFloor ? k.floor : k.surface,
    scaler: scaler,
  );

  /// Counts.
  final Color quiet;
  final Color onQuiet;

  /// The name of the selected zone.
  final Color loud;
  final Color onLoud;

  /// What faded markers fade toward.
  final Color ground;
  final TextScaler scaler;

  @override
  bool operator ==(Object other) =>
      other is TagStyle &&
      other.quiet == quiet &&
      other.onQuiet == onQuiet &&
      other.loud == loud &&
      other.onLoud == onLoud &&
      other.ground == ground &&
      other.scaler == scaler;

  @override
  int get hashCode => Object.hash(quiet, onQuiet, loud, onLoud, ground, scaler);
}

/// The count, the name and the problems of one zone.
class _Tag {
  _Tag(this.zone);

  final Zone zone;
  int count = 0;
  int alerts = 0;

  /// The resting count beside the building. 0 is hidden, 1 is there.
  final StepSpring pin = StepSpring(Mass.kg5);

  /// The name over the zone while it is selected.
  final StepSpring label = StepSpring(Mass.kg5);

  /// The marker for problems.
  final StepSpring marker = StepSpring(Mass.kg5);

  /// Rolls from the old count to the new one.
  final StepSpring roll = StepSpring(Mass.kg15, 1);

  TextPainter? name;
  TextPainter? number;
  TextPainter? oldNumber;
  TextPainter? problems;

  /// Where each part was drawn last, for taps.
  Rect pinRect = Rect.zero;
  Rect labelRect = Rect.zero;
  Rect markerRect = Rect.zero;

  /// What the label points at.
  Offset labelTip = Offset.zero;

  List<StepSpring> get springs => [pin, label, marker, roll];

  void dispose() {
    for (final p in [name, number, oldNumber, problems]) {
      p?.dispose();
    }
    name = number = oldNumber = problems = null;
  }
}

/// Everything written on the map: counts beside the building, the name of the
/// selected zone over it, and markers where something is broken.
class MapTags {
  final List<_Tag> _tags = [for (final z in Zone.values) _Tag(z)];
  TagStyle? _style;
  Zone? _selected;
  bool _named = true;
  double _clock = 0;

  /// Where the resting count of each zone points, in picture units. They hang
  /// around the outside, so they don't cover people.
  static final _anchors = {
    Zone.lockers: (at: _overWindows(3.6), below: false),
    Zone.cardio: (at: _overWindows(14), below: false),
    Zone.studio: (at: _overMirrors(8.3), below: false),
    Zone.recovery: (at: _overMirrors(13.6), below: false),
    Zone.strength: (at: Iso.at(8.2, 6.4, .8), below: false),
    Zone.platforms: (at: _underLeft(11.3), below: true),
    Zone.frontDesk: (at: _underLeft(18.1), below: true),
    Zone.machines: (at: _underRight(8.3), below: true),
  };

  static Offset _overWindows(double x) =>
      Iso.at(x, ClubPlan.wall, ClubPlan.wallHeight);
  static Offset _overMirrors(double y) =>
      Iso.at(ClubPlan.wall, y, ClubPlan.wallHeight);
  static Offset _underLeft(double x) =>
      Iso.at(x, ClubPlan.depth, -ClubPlan.slab);
  static Offset _underRight(double y) =>
      Iso.at(ClubPlan.width, y, -ClubPlan.slab);

  void update({
    required Map<Zone, int> people,
    required Map<Zone, int> alerts,
    required Zone? selected,
    required bool named,
    required TagStyle style,
  }) {
    _selected = selected;
    _named = named;
    final restyled = style != _style;
    _style = style;
    for (final t in _tags) {
      if (restyled) t.dispose();
      final count = people[t.zone] ?? 0;
      if (t.number == null || t.count != count) {
        t.oldNumber?.dispose();
        t.oldNumber = t.number;
        t.number = _lay('$count', KType.micro.weight(760).tabular);
        t.count = count;
        t.roll
          ..value = t.oldNumber == null ? 1 : 0
          ..target = 1;
      }
      final problems = alerts[t.zone] ?? 0;
      if (t.problems == null || t.alerts != problems) {
        // The last number stays while the marker shrinks away.
        if (problems > 0 || t.problems == null) {
          t.problems?.dispose();
          t.problems = _lay('$problems', KType.micro.weight(800));
        }
        t.alerts = problems;
      }
      t.name ??= _lay(t.zone.label, KType.label);
    }
  }

  TextPainter _lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style.tint(const Color(0xFFFFFFFF))),
    textDirection: TextDirection.ltr,
    textScaler: _style!.scaler,
  )..layout();

  /// [built] is the time since the building was ready, in seconds.
  void tick(double dt, {required double built}) {
    _clock += dt;
    for (final (i, t) in _tags.indexed) {
      _aim(t, built > i * .045);
      for (final s in t.springs) {
        s.step(dt);
      }
    }
  }

  void _aim(_Tag t, bool ready) {
    final chosen = t.zone == _selected;
    t.pin.target = _named && ready && _selected == null && t.count > 0 ? 1 : 0;
    t.label.target = _named && ready && chosen ? 1 : 0;
    t.marker.target = ready && t.alerts > 0 ? 1 : 0;
  }

  void finish() {
    for (final t in _tags) {
      _aim(t, true);
      for (final s in t.springs) {
        s.finish();
      }
    }
  }

  bool get resting => _tags.every((t) => t.springs.every((s) => s.resting));

  /// The zone whose tag is at [p].
  Zone? at(Offset p) {
    for (final t in _tags) {
      if (t.pin.target > 0 && t.pinRect.inflate(8).contains(p) ||
          t.label.target > 0 && t.labelRect.inflate(4).contains(p) ||
          t.marker.target > 0 && t.markerRect.inflate(8).contains(p)) {
        return t.zone;
      }
    }
    return null;
  }

  void dispose() {
    for (final t in _tags) {
      t.dispose();
    }
  }

  // --------------------------------------------------------------- drawing

  static const _tail = 4.0;
  static const _margin = 3.0;

  void paint(Canvas canvas, MapFit fit, FloorScene scene) {
    _Tag? chosen;
    for (final t in _tags) {
      if (t.pin.value > .01) _paintPin(canvas, t, fit, scene);
      if (t.label.value > .01) {
        _placeLabel(t, fit, scene);
        if (t.zone == _selected || chosen == null) chosen = t;
      }
    }
    for (final t in _tags) {
      if (t.marker.value > .01) _paintMarker(canvas, t, fit, scene, chosen);
    }
    for (final t in _tags) {
      if (t.label.value > .01) _paintLabel(canvas, t);
    }
  }

  void _paintPin(Canvas canvas, _Tag t, MapFit fit, FloorScene scene) {
    final anchor = _anchors[t.zone]!;
    final tip =
        fit.toScreen(anchor.at + scene.sway) + Offset(0, anchor.below ? 3 : -3);
    final n = t.number!;
    final height = n.height + 3;
    final width = math.max(height, n.width + 10);
    final rect = _inside(
      Rect.fromLTWH(
        tip.dx - width / 2,
        anchor.below ? tip.dy + _tail : tip.dy - _tail - height,
        width,
        height,
      ),
      fit.size,
    );
    t.pinRect = rect;
    _grown(canvas, tip, t.pin.value, () {
      _bubble(canvas, rect, tip, _style!.quiet, 6);
      _number(canvas, t, rect.center, _style!.onQuiet);
    });
  }

  void _paintLabel(Canvas canvas, _Tag t) {
    final rect = t.labelRect;
    final name = t.name!;
    final n = t.number!;
    _grown(canvas, t.labelTip, t.label.value, () {
      _bubble(canvas, rect, t.labelTip, _style!.loud, 9);
      _text(
        canvas,
        name,
        Offset(rect.left + 11, rect.center.dy - name.height / 2),
        _style!.onLoud,
      );
      _number(
        canvas,
        t,
        Offset(rect.right - 11 - n.width / 2, rect.center.dy),
        _style!.onLoud,
      );
    });
  }

  /// Hangs the label over the far edge of its zone, clear of what stands there.
  void _placeLabel(_Tag t, MapFit fit, FloorScene scene) {
    final height = t.name!.height + 9;
    final width = t.name!.width + 7 + t.number!.width + 22;
    final spare = t.alerts > 0 ? t.number!.height + 10 : 0.0;
    final area = ClubPlan.areas[t.zone]!;
    final x = fit.toScreen(Offset(area.center.dx - area.center.dy, 0)).dx;
    final left = clampDouble(
      x - (width + spare) / 2,
      _margin,
      math.max(_margin, fit.size.width - width - spare - _margin),
    );
    final roof = scene.roof(
      t.zone,
      (left - fit.origin.dx) / fit.scale,
      (left + width + spare - fit.origin.dx) / fit.scale,
    );
    final bottom = math.max(
      _margin + height,
      fit.toScreen(Offset(0, roof)).dy - _tail,
    );
    t
      ..labelRect = Rect.fromLTWH(left, bottom - height, width, height)
      ..labelTip = Offset(x, bottom + _tail);
  }

  void _paintMarker(
    Canvas canvas,
    _Tag t,
    MapFit fit,
    FloorScene scene,
    _Tag? chosen,
  ) {
    final n = t.problems!;
    final size = n.height + 6;
    final tip = fit.toScreen(scene.above(t.zone, 1.9));
    final bob = math.sin(_clock * 3.4 + t.zone.index * 1.7) * 2;
    final over = Rect.fromLTWH(
      tip.dx - size / 2,
      tip.dy - _tail - size - 2 + bob,
      size,
      size,
    );
    // It moves aside for the name of its own zone, and makes room for others.
    final aside = t.label.value.clamp(0.0, 1.0);
    final rect = Rect.lerp(
      over,
      Rect.fromLTWH(
        t.labelRect.right + 4,
        t.labelRect.center.dy - size / 2 + bob,
        size,
        size,
      ),
      aside,
    )!;
    t.markerRect = rect;
    final covered =
        chosen != null &&
        !identical(chosen, t) &&
        chosen.labelRect.inflate(5).overlaps(over);
    final room = covered ? 1 - chosen.label.value.clamp(0.0, 1.0) : 1.0;
    final faded = scene.dimOf(t.zone) * .7;
    Color tone(Color c) => Color.lerp(c, _style!.ground, faded)!;
    _grown(canvas, rect.bottomCenter, t.marker.value * room, () {
      _bubble(
        canvas,
        rect,
        aside > .5 ? null : rect.bottomCenter,
        tone(Plate.orange.fill),
        size / 2,
      );
      _text(
        canvas,
        n,
        rect.center - Offset(n.width / 2, n.height / 2),
        tone(Plate.orange.onFill),
      );
    });
  }

  /// Moves [r] so that it stays in the picture.
  static Rect _inside(Rect r, Size size) => r.shift(
    Offset(
      clampDouble(
            r.left,
            _margin,
            math.max(_margin, size.width - r.width - _margin),
          ) -
          r.left,
      clampDouble(
            r.top,
            _margin,
            math.max(_margin, size.height - r.height - _tail - _margin),
          ) -
          r.top,
    ),
  );

  /// Draws at [scale] around [from].
  void _grown(Canvas canvas, Offset from, double scale, VoidCallback draw) {
    canvas.save();
    canvas.translate(from.dx, from.dy);
    canvas.scale(scale);
    canvas.translate(-from.dx, -from.dy);
    draw();
    canvas.restore();
  }

  /// A rounded box with a small tail toward [tip], above or below it.
  void _bubble(
    Canvas canvas,
    Rect rect,
    Offset? tip,
    Color color,
    double radius,
  ) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    if (tip != null) {
      final up = tip.dy < rect.center.dy;
      final edge = up ? rect.top : rect.bottom;
      final inward = up ? 1.5 : -1.5;
      final inset = math.min(radius * .6 + 4, rect.width / 2);
      final x = clampDouble(tip.dx, rect.left + inset, rect.right - inset);
      path.addPath(
        Path()..addPolygon(
          up
              ? [
                  Offset(x - 4, edge + inward),
                  Offset(x, edge - _tail),
                  Offset(x + 4, edge + inward),
                ]
              : [
                  Offset(x + 4, edge + inward),
                  Offset(x, edge + _tail),
                  Offset(x - 4, edge + inward),
                ],
          true,
        ),
        Offset.zero,
      );
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  /// The count, centred on [at].
  void _number(Canvas canvas, _Tag t, Offset at, Color ink) {
    final n = t.number!;
    final old = t.oldNumber;
    final roll = t.roll.value.clamp(0.0, 1.0);
    Offset corner(TextPainter p) => at - Offset(p.width / 2, p.height / 2);
    if (old == null || roll >= 1) {
      _text(canvas, n, corner(n), ink);
      return;
    }
    canvas.save();
    canvas.clipRect(
      Rect.fromCenter(
        center: at,
        width: math.max(n.width, old.width),
        height: n.height,
      ),
    );
    _text(canvas, old, corner(old) - Offset(0, n.height * roll), ink);
    _text(canvas, n, corner(n) + Offset(0, n.height * (1 - roll)), ink);
    canvas.restore();
  }

  void _text(Canvas canvas, TextPainter p, Offset at, Color color) {
    final span = p.text! as TextSpan;
    if (span.style?.color != color) {
      p
        ..text = TextSpan(text: span.text, style: span.style?.tint(color))
        ..layout();
    }
    p.paint(canvas, at);
  }
}
