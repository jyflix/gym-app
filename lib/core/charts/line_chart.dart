import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import 'chalk_stroke.dart';
import 'chart_axes.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_words.dart';
import 'line_curve.dart';
import 'plate_bead.dart';

/// One series over time.
///
/// A small plate rolls in from the left and leaves the line behind it. Touch
/// the chart and the plate rolls to your finger. On the dark floor the line is
/// chalk.
class LineChart extends StatefulWidget {
  const LineChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 160,
    this.format,
    this.onFloor = false,
    this.goal,
    this.goalLabel,
    this.minY,
    this.nameOf,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Line chart',
  });

  final List<double> values;

  /// Names along the bottom, one per value. As many as fit are shown.
  final List<String> labels;

  /// Everything included: value bubble, plot and names.
  final double height;
  final ChartFormat? format;

  /// Colours for the dark floor, and chalk instead of ink.
  final bool onFloor;

  /// Draws a dashed line at this value.
  final double? goal;

  /// Written before the goal's number. Defaults to "Goal".
  final String? goalLabel;

  /// Bottom of the value axis. By default it is zero, or close to the lowest
  /// value when all values are far from zero.
  final double? minY;

  /// A longer name for the value bubble, such as "Thu 12 Mar". Defaults to the
  /// label.
  final String Function(int index)? nameOf;
  final String emptyText;

  /// What the chart is about, for screen readers.
  final String semanticLabel;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart>
    with TickerProviderStateMixin, ChartEntrance {
  /// Height of every point, and then of the goal, as shares of the plot.
  late final _heights = SpringSet(this);

  /// How much of the line is drawn.
  late final _pen = AnimationController.unbounded(vsync: this, value: 0)
    ..addListener(_arrive);
  bool _home = false;

  /// The plate: 0 is not there, 1 is at rest, 2 is big and rolling.
  late final _plate = AnimationController.unbounded(vsync: this, value: 0);

  /// The point the plate is at. Goes through fractions as it rolls.
  late final _roll = AnimationController.unbounded(vsync: this, value: 0);
  ChalkCrumbs? _crumbs;
  late final _readout = Readout(this);
  late final _axes = ChartAxes(this);
  final _trace = _LineTrace();

  late ChartInk _ink;
  late List<double> _values;
  late ChartScale _scale;
  int? _reading;

  /// What the bubble says. Stays while the bubble fades.
  int _said = 0;

  int get _last => _values.length - 1;
  ChartFormat get _format => widget.format ?? chartNumber;

  String _nameOf(int i) =>
      widget.nameOf?.call(i) ??
      (i < widget.labels.length ? widget.labels[i] : '');

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(LineChart old) {
    super.didUpdateWidget(old);
    final had = _values.length;
    final moved =
        !listEquals(old.values, widget.values) ||
        old.goal != widget.goal ||
        old.minY != widget.minY;
    _prepare(crossFade: moved);
    if (!moved || !entered) return;
    final still = Motion.reduced(context);
    if (had == 0) return enter(still: still);
    _reshape(had, still: still);
  }

  void _prepare({bool crossFade = false}) {
    final goal = widget.goal;
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    _values = drawable(widget.values);
    _scale = ChartScale.fit([..._values, ?goal], low: widget.minY);
    final scaler = MediaQuery.textScalerOf(context);
    _axes.renew(
      (size) => ChartFrame(
        size: size,
        scale: _scale,
        ink: _ink,
        bands: false,
        tops: [for (final v in _values) _scale.share(v)],
        labels: widget.labels,
        format: _format,
        scaler: scaler,
        lane: ChartBubble.heightOf(scaler) + 5,
        goal: goal == null
            ? null
            : '${widget.goalLabel ?? 'Goal'} ${_format(goal)}',
        goalAt: goal ?? 0,
      ),
      crossFade: crossFade,
    );
  }

  List<double> get _targets => [
    for (final v in _values) _scale.share(v),
    if (widget.goal case final goal?) _scale.share(goal),
  ];

  @override
  void enter({required bool still}) {
    if (_values.isEmpty) return;
    _heights.place(_targets);
    _roll.value = _last.toDouble();
    if (still || _last == 0) {
      _pen.value = 1;
      still ? _plate.value = 1 : _plate.springTo(1);
      return;
    }
    final pen = PenStroke(
      delay: .16,
      tail: widget.onFloor ? ChalkCrumbs.longest : 0,
    );
    _crumbs = widget.onFloor ? ChalkCrumbs(pen) : null;
    _pen.animateWith(pen);
    _plate.springTo(2);
  }

  /// The plate gets to the end of the line and settles.
  void _arrive() {
    if (_pen.value < 1 || _home) return;
    _home = true;
    if (_reading == null) _plate.springTo(1);
  }

  /// Bends the line that is on screen into the new one.
  void _reshape(int had, {required bool still}) {
    final targets = _targets;
    if (_heights.length != targets.length) {
      final goal = _heights.length > had ? _heights[had] : targets.last;
      _heights.place([
        ...resample([for (var i = 0; i < had; i++) _heights[i]], _last + 1),
        if (widget.goal != null) goal,
      ]);
      _said = math.min(_said, _last);
      _roll.value = _last.toDouble();
      if (_reading != null) _read(null);
    }
    still ? _heights.place(targets) : _heights.aim(targets);
  }

  void _read(int? mark) {
    final still = Motion.reduced(context);
    final to = (mark ?? _last).toDouble();
    final size = mark == null ? 1.0 : 2.0;
    if (still) {
      _roll.value = to;
      _plate.value = size;
    } else {
      // Light under the finger, heavy on the way home.
      final mass = mark == null ? Mass.kg15 : Mass.kg5;
      _roll.springTo(to, mass: mass);
      if (_home) _plate.springTo(size, mass: mass);
    }
    mark == null
        ? _readout.close(still: still)
        : _readout.open(to, still: still);
    setState(() {
      _reading = mark;
      _said = mark ?? _said;
    });
  }

  @override
  void dispose() {
    _heights.dispose();
    _pen.dispose();
    _plate.dispose();
    _roll.dispose();
    _readout.dispose();
    _axes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_values.isEmpty) {
      return EmptyChart(
        height: widget.height,
        semanticLabel: widget.semanticLabel,
        text: widget.emptyText,
        onFloor: widget.onFloor,
      );
    }
    String say(int i) => named(_format(_values[i]), _nameOf(i));
    final goal = widget.goal;
    return ChartTouch(
      count: _values.length,
      reading: _reading,
      markAt: (at) => _axes.frame(context.size!).nearest(at.dx),
      onRead: _read,
      label: widget.semanticLabel,
      summary: [
        summarise(_values, format: _format, nameOf: _nameOf),
        if (goal != null) '${widget.goalLabel ?? 'Goal'} ${_format(goal)}.',
      ].join(' '),
      describe: say,
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            CustomPaint(painter: AxisTextPainter(_axes)),
            RepaintBoundary(
              child: CustomPaint(
                painter: _LinePainter(
                  axes: _axes,
                  trace: _trace,
                  ink: _ink,
                  chalk: widget.onFloor,
                  count: _values.length,
                  heights: _heights,
                  pen: _pen,
                  plate: _plate,
                  roll: _roll,
                  readout: _readout,
                  crumbs: _crumbs,
                ),
              ),
            ),
            ChartBubble(
              readout: _readout,
              ink: _ink,
              value: _values[_said],
              format: _format,
              name: _nameOf(_said),
              anchor: (size) {
                final frame = _axes.frame(size);
                return Offset(
                  frame.x(_readout.x.value),
                  ChartBubble.heightOf(MediaQuery.textScalerOf(context)),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// The line as it was last drawn. Kept between paints, so reading a value does
/// not trace the whole line again.
class _LineTrace {
  final chalk = ChalkStroke();
  ChartFrame? _frame;
  int _stamp = -1;
  late LineCurve curve;
  late Path wash;

  void follow(ChartFrame frame, SpringSet heights, int count) {
    if (identical(frame, _frame) && heights.stamp == _stamp) return;
    _frame = frame;
    _stamp = heights.stamp;
    curve = LineCurve(
      left: frame.x(0),
      step: frame.step,
      heights: [for (var i = 0; i < count; i++) frame.y(heights[i])],
    );
    wash = curve.area(frame.y(frame.scale.share(0)));
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.axes,
    required this.trace,
    required this.ink,
    required this.chalk,
    required this.count,
    required this.heights,
    required this.pen,
    required this.plate,
    required this.roll,
    required this.readout,
    required this.crumbs,
  }) : super(
         repaint: Listenable.merge([heights, pen, plate, roll, readout.motion]),
       );

  final ChartAxes axes;
  final _LineTrace trace;
  final ChartInk ink;
  final bool chalk;
  final int count;
  final SpringSet heights;
  final AnimationController pen;
  final Animation<double> plate;
  final AnimationController roll;
  final Readout readout;
  final ChalkCrumbs? crumbs;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = axes.frame(size);
    if (heights.isEmpty) return frame.paintGrid(canvas);
    trace.follow(frame, heights, count);
    final curve = trace.curve;
    final drawn = pen.value.clamp(0.0, 1.0);

    final goal = heights.length > count ? heights[count] : null;
    frame.paintGrid(canvas, goal: goal);
    if (goal != null) frame.paintGoal(canvas, goal, drawn);
    if (readout.shown > 0) {
      frame.paintPole(
        canvas,
        frame.x(readout.x.value),
        frame.plot.bottom,
        alpha: readout.shown,
        goal: goal,
      );
    }

    // The plate is where it wants to be, but never ahead of the line.
    final tip = curve.samples.at(curve.samples.length * drawn);
    final home = curve.at(roll.value.clamp(0, count - 1));
    final leads = drawn < 1 && home.dx > tip.dx;
    final at = leads ? tip : home;
    final grown = plate.value;
    final radius = grown < 1
        ? PlateBead.rest * grown
        : PlateBead.rest + (PlateBead.rolling - PlateBead.rest) * (grown - 1);

    canvas.save();
    if (radius > 0) {
      // A true gap around the plate, whatever the chart sits on.
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((Offset.zero & size).inflate(20))
          ..addOval(Rect.fromCircle(center: at, radius: radius + 2)),
      );
    }
    if (drawn > 0 && count > 1) _paintLine(canvas, frame, curve, drawn, tip.dx);
    canvas.restore();

    final since = pen.lastElapsedDuration;
    if (crumbs != null && since != null) {
      crumbs!.paint(
        canvas,
        curve.samples,
        since.inMicroseconds / Duration.microsecondsPerSecond,
        ink.line,
      );
    }
    final speed = leads
        ? pen.velocity * curve.samples.length
        : roll.velocity * frame.step;
    PlateBead(fill: ink.line, slot: ink.onLine).paint(
      canvas,
      at,
      radius: radius,
      turn: PlateBead.turnFor(at.dx),
      smear: PlateBead.turnFor(speed / 60),
    );
  }

  void _paintLine(
    Canvas canvas,
    ChartFrame frame,
    LineCurve curve,
    double drawn,
    double tip,
  ) {
    final plot = frame.plot;
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(plot.left, 0, tip, plot.bottom));
    canvas.drawPath(trace.wash, Paint()..shader = _washShader(frame));
    canvas.restore();

    if (chalk) {
      trace.chalk
        ..follow(curve)
        ..paint(canvas, drawn, ink.line);
      return;
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = ink.line;
    if (drawn == 1) {
      canvas.drawPath(curve.path, stroke);
    } else {
      for (final part in curve.path.computeMetrics()) {
        canvas.drawPath(part.extractPath(0, part.length * drawn), stroke);
      }
    }
  }

  /// Strongest far from zero, on both sides of it.
  ui.Shader _washShader(ChartFrame frame) {
    final plot = frame.plot;
    final strong = ink.line.withValues(alpha: .17);
    final weak = ink.line.withValues(alpha: .01);
    return ui.Gradient.linear(
      plot.topCenter,
      plot.bottomCenter,
      [strong, weak, strong],
      [0, 1 - frame.scale.share(0), 1],
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => true;
}
