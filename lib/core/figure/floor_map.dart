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
  final _Tags _tags = _Tags();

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

  TextScaler get _textScaler =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);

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
      scene.match(_people);
    }
    _tags.update(
      people: widget.showLabels ? _people : const {},
      alerts: widget.alerts,
      selected: widget.selected,
      named: widget.showLabels,
      style: _TagStyle.of(k, onFloor: widget.onFloor, scaler: _textScaler),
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
    // People walking around don't need 120 frames a second.
    if (scene.calm && now - _last < const Duration(milliseconds: 14)) return;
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
          final fit = _Fit(
            box.biggest,
            tagSize: widget.showLabels ? _textScaler.scale(10) / 10 : 0,
            ratio: MediaQuery.devicePixelRatioOf(context),
          );
          final map = RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              willChange: true,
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
class _Fit {
  _Fit(this.size, {required double tagSize, required double ratio}) {
    const width = ClubPlan.width + ClubPlan.depth + 1.1;
    // The counts need some room above and a little less below.
    final above = 4 + 22 * tagSize;
    final below = 4 + 10 * tagSize;
    scale = math.min(
      size.width / width,
      math.max(1, size.height - above - below) / (_bottom - _top),
    );
    final spare = size.height - (_bottom - _top) * scale;
    final corner = Offset(
      (size.width - (ClubPlan.width - ClubPlan.depth) * scale) / 2,
      spare * above / (above + below) - _top * scale,
    );
    // On whole pixels, so that the model is drawn sharp.
    origin = Offset(
      (corner.dx * ratio).roundToDouble() / ratio,
      (corner.dy * ratio).roundToDouble() / ratio,
    );
    density = math.min(40, scale * (ratio < 1.5 ? 3 : ratio));
  }

  static const _top = -ClubPlan.wallHeight * Iso.rise;
  static const _bottom =
      (ClubPlan.width + ClubPlan.depth) / 2 + ClubPlan.slab * Iso.rise;

  final Size size;

  /// Logical pixels per picture unit.
  late final double scale;

  /// Pixels per picture unit that the model is rendered with: those of the
  /// screen, but enough for a phone in any case and not too many on a big one.
  late final double density;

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
    // Things stand up from the floor, so fingers land a little above it.
    final floor = Iso.floor(picture, ClubPlan.tile + .4);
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
  final _Tags tags;
  final _Fit fit;
  final Map<Zone, String> labels;
  final Zone? selected;
  final ValueChanged<Zone>? onTap;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(fit.origin.dx, fit.origin.dy);
    canvas.scale(fit.scale);
    scene.paint(canvas, fit.density);
    canvas.restore();
    tags.paint(canvas, fit, scene);
  }

  @override
  bool shouldRepaint(_FloorMapPainter old) =>
      old.scene != scene ||
      old.fit.size != fit.size ||
      old.fit.density != fit.density ||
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
class _TagStyle {
  const _TagStyle({
    required this.quiet,
    required this.onQuiet,
    required this.loud,
    required this.onLoud,
    required this.ground,
    required this.scaler,
  });

  factory _TagStyle.of(
    KPalette k, {
    required bool onFloor,
    required TextScaler scaler,
  }) => _TagStyle(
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
      other is _TagStyle &&
      other.quiet == quiet &&
      other.onQuiet == onQuiet &&
      other.loud == loud &&
      other.onLoud == onLoud &&
      other.ground == ground &&
      other.scaler == scaler;

  @override
  int get hashCode => Object.hash(quiet, onQuiet, loud, onLoud, ground, scaler);
}

/// A count that rolls over to the next one when it changes.
class _Count {
  _Count(this._style, this._scaler, int value) {
    _now = _lay(value);
  }

  final TextStyle _style;
  final TextScaler _scaler;
  late TextPainter _now;
  TextPainter? _before;

  double get width => _now.width;
  double get height => _now.height;

  TextPainter _lay(int value) => TextPainter(
    text: TextSpan(text: '$value', style: _style),
    textDirection: TextDirection.ltr,
    textScaler: _scaler,
  )..layout();

  void change(int value) {
    _before?.dispose();
    _before = _now;
    _now = _lay(value);
  }

  /// Draws it around [centre], [roll] of the way from the last count to this.
  void paint(Canvas canvas, Offset centre, double roll) {
    final before = _before;
    Offset corner(TextPainter p) => centre - Offset(p.width / 2, p.height / 2);
    if (before == null || roll >= 1) {
      _now.paint(canvas, corner(_now));
      return;
    }
    canvas.save();
    canvas.clipRect(
      Rect.fromCenter(
        center: centre,
        width: math.max(_now.width, before.width),
        height: height,
      ),
    );
    before.paint(canvas, corner(before) - Offset(0, height * roll));
    _now.paint(canvas, corner(_now) + Offset(0, height * (1 - roll)));
    canvas.restore();
  }

  void dispose() {
    _now.dispose();
    _before?.dispose();
  }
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

  /// Progress from the last count to this one.
  final StepSpring roll = StepSpring(Mass.kg15, 1);

  _Count? pinCount;
  _Count? labelCount;
  TextPainter? name;
  TextPainter? problems;

  /// Where each part was drawn last.
  Rect pinRect = Rect.zero;
  Rect labelRect = Rect.zero;
  Rect markerRect = Rect.zero;

  /// What the label points at.
  Offset labelTip = Offset.zero;

  List<StepSpring> get springs => [pin, label, marker, roll];

  /// Forgets the laid out text, for a new style.
  void dispose() {
    pinCount?.dispose();
    labelCount?.dispose();
    name?.dispose();
    problems?.dispose();
    pinCount = labelCount = null;
    name = problems = null;
  }
}

/// Everything written on the map: counts beside the building, the name of the
/// selected zone over it, and markers where something is broken.
class _Tags {
  final List<_Tag> _tags = [for (final z in Zone.values) _Tag(z)];
  _TagStyle? _style;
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
    required _TagStyle style,
  }) {
    _selected = selected;
    _named = named;
    if (style != _style) {
      _style = style;
      for (final t in _tags) {
        t.dispose();
      }
    }
    for (final t in _tags) {
      _write(t, people[t.zone] ?? 0, alerts[t.zone] ?? 0, style);
    }
  }

  void _write(_Tag t, int count, int alerts, _TagStyle style) {
    if (t.pinCount != null && t.count != count) {
      t.pinCount!.change(count);
      t.labelCount!.change(count);
      t.roll
        ..value = 0
        ..target = 1;
    }
    t
      ..count = count
      ..pinCount ??= _Count(
        KType.micro.weight(760).tabular.tint(style.onQuiet),
        style.scaler,
        count,
      )
      ..labelCount ??= _Count(
        KType.label.weight(820).tabular.tint(style.onLoud),
        style.scaler,
        count,
      )
      ..name ??= _lay(t.zone.label, KType.label.tint(style.onLoud));
    if (t.problems == null || t.alerts != alerts && alerts > 0) {
      // The last number stays while the marker shrinks away.
      t.problems?.dispose();
      t.problems = _lay(
        '$alerts',
        KType.micro.weight(800).tint(Plate.orange.onFill),
      );
    }
    t.alerts = alerts;
  }

  TextPainter _lay(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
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
      final parts = [
        (t.pin, t.pinRect),
        (t.label, t.labelRect),
        (t.marker, t.markerRect),
      ];
      if (parts.any((e) => e.$1.target > 0 && e.$2.inflate(3).contains(p))) {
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

  void paint(Canvas canvas, _Fit fit, FloorScene scene) {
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

  void _paintPin(Canvas canvas, _Tag t, _Fit fit, FloorScene scene) {
    final anchor = _anchors[t.zone]!;
    final tip =
        fit.toScreen(anchor.at + scene.sway) + Offset(0, anchor.below ? 3 : -3);
    final count = t.pinCount!;
    final height = count.height + 3;
    final width = math.max(height, count.width + 10);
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
      count.paint(canvas, rect.center, t.roll.value);
    });
  }

  /// Hangs the label over the far edge of its zone, clear of what stands there.
  void _placeLabel(_Tag t, _Fit fit, FloorScene scene) {
    final height = t.name!.height + 9;
    final width = t.name!.width + 8 + t.labelCount!.width + 22;
    final spare = t.alerts > 0 ? t.problems!.height + 10 : 0.0;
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

  void _paintLabel(Canvas canvas, _Tag t) {
    final rect = t.labelRect;
    _grown(canvas, t.labelTip, t.label.value, () {
      _bubble(canvas, rect, t.labelTip, _style!.loud, 9);
      t.name!.paint(
        canvas,
        Offset(rect.left + 11, rect.center.dy - t.name!.height / 2),
      );
      t.labelCount!.paint(
        canvas,
        Offset(rect.right - 11 - t.labelCount!.width / 2, rect.center.dy),
        t.roll.value,
      );
    });
  }

  /// [chosen] is the tag whose label shows, if any.
  void _paintMarker(
    Canvas canvas,
    _Tag t,
    _Fit fit,
    FloorScene scene,
    _Tag? chosen,
  ) {
    final n = t.problems!;
    final size = n.height + 6;
    final tip = fit.toScreen(scene.above(t.zone));
    final bob = math.sin(_clock * 3.4 + t.zone.index * 1.7) * 2;
    final over = _besidePins(
      Rect.fromLTWH(tip.dx - size / 2, tip.dy - _tail - size - 2, size, size),
    ).shift(Offset(0, bob));
    // It moves aside for the name of its own zone, and makes room for others.
    final aside = clampDouble(t.label.value, 0, 1);
    final beside = Rect.fromLTWH(
      t.labelRect.right + 4,
      t.labelRect.center.dy - size / 2 + bob,
      size,
      size,
    );
    final rect = Rect.lerp(over, beside, aside)!;
    t.markerRect = rect;
    final covered =
        chosen != null &&
        !identical(chosen, t) &&
        chosen.labelRect.inflate(5).overlaps(over);
    final room = covered ? 1 - clampDouble(chosen.label.value, 0, 1) : 1.0;
    _grown(canvas, rect.bottomCenter, t.marker.value * room, () {
      _bubble(
        canvas,
        rect,
        aside > .5 ? null : rect.bottomCenter,
        Color.lerp(
          Plate.orange.fill,
          _style!.ground,
          scene.dimOf(t.zone) * .7,
        )!,
        size / 2,
      );
      n.paint(canvas, rect.center - Offset(n.width / 2, n.height / 2));
    });
  }

  /// Moves [r] sideways when a count is in the way.
  Rect _besidePins(Rect r) {
    for (final t in _tags) {
      final pin = t.pinRect.inflate(3);
      if (t.pin.target == 0 || !pin.overlaps(r)) continue;
      r = r.shift(
        Offset(
          r.center.dx < pin.center.dx ? pin.left - r.right : pin.right - r.left,
          0,
        ),
      );
    }
    return r;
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
}
