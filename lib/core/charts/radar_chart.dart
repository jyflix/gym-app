import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import '../theme/tokens.dart';
import 'chart_axes.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_legend.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_words.dart';
import 'plate_bead.dart';

/// Balance between a handful of things, such as muscles or skills.
///
/// The shape grows from the middle and flexes when its values change. Touch it
/// and a plate rolls around its edge to the corner you want to read.
class RadarChart extends StatefulWidget {
  const RadarChart({
    super.key,
    required this.axes,
    this.compare,
    this.size = 240,
    this.max,
    this.format,
    this.name = 'Now',
    this.compareName = 'Before',
    this.onFloor = false,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Balance',
  });

  /// Three or more, clockwise from the top.
  final List<(String label, double value)> axes;

  /// Earlier values for the same axes, drawn as a second outline.
  final List<double>? compare;

  /// The most height it takes. A narrow chart takes less, to fit its web.
  final double size;

  /// The value at the rim. Defaults to 1 when every value is 1 or less, and to
  /// the highest value otherwise.
  final double? max;
  final ChartFormat? format;

  /// What the shape and the outline are called in the legend.
  final String name;
  final String compareName;

  /// Colours for the dark floor.
  final bool onFloor;
  final String emptyText;

  /// What the chart is about, for screen readers.
  final String semanticLabel;

  @override
  State<RadarChart> createState() => _RadarChartState();
}

class _RadarChartState extends State<RadarChart>
    with TickerProviderStateMixin, ChartEntrance {
  /// Distance of every corner from the middle, as a share of the radius.
  late final _reach = SpringSet(this, mass: Mass.kg25);
  late final _past = SpringSet(this, mass: Mass.kg25);
  late final _readout = Readout(this);

  late ChartInk _ink;
  List<TextPainter> _names = const [];
  int? _reading;
  int _said = 0;

  int get _count => widget.axes.length;
  ChartFormat get _format => widget.format ?? chartNumber;
  List<double> get _values => drawable([for (final (_, v) in widget.axes) v]);

  double get _rim {
    if (widget.max case final max?) return max;
    final most = [..._values, ...?widget.compare].fold(0.0, math.max);
    return most <= 1 ? 1 : most;
  }

  List<double> _sharesOf(List<double>? values) => [
    for (var i = 0; i < _count; i++)
      values == null || i >= values.length
          ? 0
          : (values[i] / _rim).clamp(0.0, 1.0),
  ];

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(RadarChart old) {
    super.didUpdateWidget(old);
    _prepare();
    final moved =
        !listEquals(old.axes, widget.axes) ||
        !listEquals(old.compare, widget.compare) ||
        old.max != widget.max;
    if (!entered || !moved) return;
    final still = Motion.reduced(context);
    if (_reach.length != _count) {
      _said = 0;
      if (_reading != null) _read(null);
      return enter(still: still);
    }
    _send(_reach, _sharesOf(_values), still: still);
    _send(_past, _sharesOf(widget.compare), still: still);
  }

  void _prepare() {
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    for (final n in _names) {
      n.dispose();
    }
    // Names grow less than other text, or there is no room left for the web.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    _names = [
      for (final (name, _) in widget.axes)
        TextPainter(
          text: TextSpan(text: name, style: _ink.axisStyle),
          textDirection: TextDirection.ltr,
          textScaler: scaler,
          maxLines: 1,
        )..layout(),
    ];
  }

  @override
  void enter({required bool still}) {
    _reach.place(List.filled(_count, 0));
    _past.place(List.filled(_count, 0));
    double around(int i) => .1 + .045 * i;
    _send(_past, _sharesOf(widget.compare), still: still, delay: around);
    _send(_reach, _sharesOf(_values), still: still, delay: around);
  }

  static void _send(
    SpringSet set,
    List<double> to, {
    required bool still,
    double Function(int i)? delay,
  }) => still ? set.place(to) : set.aim(to, delay: delay);

  void _read(int? axis) {
    final still = Motion.reduced(context);
    if (axis == null) {
      _readout.close(still: still);
    } else {
      // Goes the short way round, so the plate never cuts across.
      final from = _readout.shown < .05 ? axis.toDouble() : _readout.x.value;
      final turns = ((from - axis) / _count).round();
      _readout.open((axis + turns * _count).toDouble(), still: still);
    }
    setState(() {
      _reading = axis;
      _said = axis ?? _said;
    });
  }

  @override
  void dispose() {
    _reach.dispose();
    _past.dispose();
    _readout.dispose();
    for (final n in _names) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_count < 3) {
      return EmptyChart(
        height: widget.size * .6,
        semanticLabel: widget.semanticLabel,
        text: widget.emptyText,
        onFloor: widget.onFloor,
      );
    }
    final values = _values;
    final compare = widget.compare;
    String say(int i) => [
      '${widget.axes[i].$1} ${_format(values[i])}',
      if (compare != null && i < compare.length)
        '${widget.compareName} ${_format(compare[i])}',
    ].join(', ');
    var top = 0;
    for (final (i, v) in values.indexed) {
      if (v > values[top]) top = i;
    }
    _RadarPlan plan(Size size) => _RadarPlan(size, _names);
    final half = ChartBubble.heightOf(MediaQuery.textScalerOf(context)) / 2;

    final chart = ChartTouch(
      count: _count,
      reading: _reading,
      markAt: (at) {
        final width = context.size!.width;
        return plan(
          Size(width, _RadarPlan.heightFor(width, widget.size, _names)),
        ).nearest(at);
      },
      onRead: _read,
      label: widget.semanticLabel,
      summary: [
        'Highest ${say(top)}',
        for (var i = 0; i < _count; i++) say(i),
      ].join('. '),
      describe: say,
      child: CustomSingleChildLayout(
        delegate: _RadarSize(widget.size, _names),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            CustomPaint(painter: _WebPainter(_names, _ink)),
            RepaintBoundary(
              child: CustomPaint(
                painter: _ShapePainter(
                  names: _names,
                  ink: _ink,
                  reach: _reach,
                  past: compare == null ? null : _past,
                  readout: _readout,
                ),
              ),
            ),
            ChartBubble(
              readout: _readout,
              ink: _ink,
              value: values[_said],
              format: _format,
              name: widget.axes[_said].$1,
              // Takes the place of the name, which it repeats.
              anchor: (size) =>
                  plan(size).nameAt(_readout.x.value) + Offset(0, half),
            ),
          ],
        ),
      ),
    );
    if (compare == null) return chart;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        chart,
        const V(Gap.md),
        ExcludeSemantics(
          child: ChartLegend(
            onFloor: widget.onFloor,
            items: [
              LegendItem(widget.name, color: _ink.line),
              LegendItem(
                widget.compareName,
                color: _ink.text,
                mark: LegendMark.line,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Where the corners are. The web is as big as the names around it allow, and
/// sits in the middle of the room it takes.
class _RadarPlan {
  _RadarPlan(Size size, this._names) : count = _names.length {
    final line = _lineOf(_names);
    var up = 0.0;
    var down = 0.0;
    for (var i = 0; i < count; i++) {
      final dy = direction(i.toDouble()).dy;
      up = math.max(up, -dy);
      down = math.max(down, dy);
    }
    radius = (size.height - line * 2) / (up + down);
    for (final (i, name) in _names.indexed) {
      final dx = direction(i.toDouble()).dx.abs();
      if (dx > .1) {
        radius = math.min(radius, (size.width / 2 - name.width - _air) / dx);
      }
    }
    radius = math.max(_least, radius);
    height = radius * (up + down) + line * 2;
    middle = Offset(size.width / 2, size.height / 2 + radius * (up - down) / 2);
  }

  /// The height a chart needs, up to [most].
  static double heightFor(double width, double most, List<TextPainter> names) =>
      _RadarPlan(Size(width, most), names).height;

  static double _lineOf(List<TextPainter> names) =>
      names.fold(0.0, (h, n) => math.max(h, n.height)) + 6;

  static const _least = 24.0;
  static const _air = 9.0;

  final List<TextPainter> _names;
  final int count;
  late final Offset middle;
  late double radius;

  /// From the top of the highest name to the bottom of the lowest.
  late final double height;

  Offset direction(double axis) =>
      Offset.fromDirection(axis / count * 2 * math.pi - math.pi / 2);

  Offset at(double axis, double share) =>
      middle + direction(axis) * radius * share;

  /// A corner of the shape, or a place on the edge between two corners.
  Offset corner(double axis, SpringSet reach) {
    final low = axis.floor();
    final part = axis - low;
    Offset end(int i) => at(i.toDouble(), math.max(0, reach[i % count]));
    return Offset.lerp(end(low), end(low + 1), part)!;
  }

  Path shape(SpringSet reach) => Path()
    ..addPolygon([
      for (var i = 0; i < count; i++) at(i.toDouble(), math.max(0, reach[i])),
    ], true);

  int nearest(Offset at) {
    final angle = (at - middle).direction + math.pi / 2;
    return (angle / (2 * math.pi) * count).round() % count;
  }

  /// Where the name on [axis] goes.
  Rect nameRect(int axis) {
    final name = _names[axis % count];
    final d = direction(axis.toDouble());
    final anchor = middle + d * radius;
    final dx = d.dx.abs() <= .1
        ? -name.width / 2
        : d.dx > 0
        ? _air
        : -name.width - _air;
    final dy = d.dx.abs() <= .1
        ? (d.dy < 0 ? -name.height - 5 : 5.0)
        : -name.height / 2 + d.dy * name.height * .4;
    return anchor + Offset(dx, dy) & name.size;
  }

  /// The middle of the name on [axis], or a place between two names.
  Offset nameAt(double axis) {
    final low = axis.floor();
    return Offset.lerp(
      nameRect(low).center,
      nameRect(low + 1).center,
      axis - low,
    )!;
  }
}

class _RadarSize extends SingleChildLayoutDelegate {
  _RadarSize(this.most, this.names);

  final double most;
  final List<TextPainter> names;

  @override
  Size getSize(BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : most;
    return Size(width, _RadarPlan.heightFor(width, most, names));
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(getSize(constraints));

  @override
  bool shouldRelayout(_RadarSize old) => old.most != most || old.names != names;
}

/// Three rings, the spokes, and the names.
class _WebPainter extends CustomPainter {
  _WebPainter(this.names, this.ink);

  final List<TextPainter> names;
  final ChartInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = _RadarPlan(size, names);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = ink.grid;
    final web = Path();
    for (var ring = 1; ring <= 3; ring++) {
      web.addPolygon([
        for (var i = 0; i < plan.count; i++) plan.at(i.toDouble(), ring / 3),
      ], true);
    }
    for (final (i, name) in names.indexed) {
      final end = plan.at(i.toDouble(), 1);
      web
        ..moveTo(plan.middle.dx, plan.middle.dy)
        ..lineTo(end.dx, end.dy);
      name.paint(canvas, plan.nameRect(i).topLeft);
    }
    canvas.drawPath(web, line);
  }

  @override
  bool shouldRepaint(_WebPainter old) => old.names != names || old.ink != ink;
}

class _ShapePainter extends CustomPainter {
  _ShapePainter({
    required this.names,
    required this.ink,
    required this.reach,
    required this.past,
    required this.readout,
  }) : super(repaint: Listenable.merge([reach, past, readout.motion]));

  final List<TextPainter> names;
  final ChartInk ink;
  final SpringSet reach;
  final SpringSet? past;
  final Readout readout;

  @override
  void paint(Canvas canvas, Size size) {
    if (reach.isEmpty) return;
    final plan = _RadarPlan(size, names);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round;
    final read = readout.show.value;
    final at = plan.corner(readout.x.value, reach);
    final bead = read <= 0 ? 0.0 : PlateBead.rolling * read;

    canvas.save();
    if (bead > 0) {
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((Offset.zero & size).inflate(20))
          ..addOval(Rect.fromCircle(center: at, radius: bead + 2)),
      );
    }
    final shape = plan.shape(reach);
    canvas.drawPath(shape, Paint()..color = ink.line.withValues(alpha: .16));
    if (past case final past?) {
      canvas.drawPath(
        plan.shape(past),
        edge
          ..strokeWidth = 1.5
          ..color = ink.text.withValues(alpha: .8),
      );
    }
    canvas.drawPath(
      shape,
      edge
        ..strokeWidth = 2.5
        ..color = ink.line,
    );
    final dot = Paint()..color = ink.line;
    for (var i = 0; i < plan.count; i++) {
      canvas.drawCircle(plan.corner(i.toDouble(), reach), 3.5, dot);
    }
    canvas.restore();
    PlateBead(fill: ink.line, slot: ink.onLine).paint(
      canvas,
      at,
      radius: bead,
      turn: readout.x.value * 2 * math.pi / plan.count * 3,
    );
  }

  @override
  bool shouldRepaint(_ShapePainter old) => true;
}
