import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import 'chart_axes.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_words.dart';

/// Upright bars on one baseline, each made of one or more parts.
///
/// The shared body of `BarChart` and `StackedBars`. Use those instead.
class ColumnChart extends StatefulWidget {
  const ColumnChart({
    super.key,
    required this.columns,
    required this.labels,
    required this.height,
    required this.format,
    required this.nameOf,
    required this.describe,
    required this.summary,
    required this.onFloor,
    required this.emptyText,
    required this.semanticLabel,
    this.colors,
    this.highlight,
    this.goal,
    this.goalLabel,
    this.onRead,
    this.onSelect,
  });

  /// One list per bar, with its parts from the bottom up. All equally long.
  final List<List<double>> columns;
  final List<String> labels;
  final double height;
  final ChartFormat format;
  final String Function(int column) nameOf;

  /// One bar in words, and the whole chart in words.
  final String Function(int column) describe;
  final String summary;
  final bool onFloor;
  final String emptyText;
  final String semanticLabel;

  /// One colour per part. A single part takes the plate colour.
  final List<Color>? colors;

  /// The bar the chart is about. The others step back.
  final int? highlight;
  final double? goal;
  final String? goalLabel;
  final ValueChanged<int?>? onRead;
  final ValueChanged<int>? onSelect;

  @override
  State<ColumnChart> createState() => _ColumnChartState();
}

class _ColumnChartState extends State<ColumnChart>
    with TickerProviderStateMixin, ChartEntrance {
  /// Length of every part of every bar, and then the height of the goal, as
  /// shares of the plot.
  late final _lengths = SpringSet(this, mass: Mass.kg25);

  /// The highlighted bar. Slides over when the highlight moves.
  late final _lead = AnimationController.unbounded(
    vsync: this,
    value: (widget.highlight ?? 0).toDouble(),
  );
  late final _readout = Readout(this);
  late final _axes = ChartAxes(this);

  late ChartInk _ink;
  late List<List<double>> _columns;
  late ChartScale _scale;
  int? _reading;

  /// The bar in the bubble. Stays while the bubble fades.
  int _said = 0;

  int get _parts => _columns.isEmpty ? 0 : _columns.first.length;
  double _total(int i) => _columns[i].fold(0, (s, v) => s + v);

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(ColumnChart old) {
    super.didUpdateWidget(old);
    final bars = _columns.length;
    final parts = _parts;
    final moved =
        old.goal != widget.goal ||
        old.columns.length != widget.columns.length ||
        [
          for (final (i, c) in widget.columns.indexed)
            listEquals(c, old.columns[i]),
        ].contains(false);
    _prepare(crossFade: moved);
    final still = Motion.reduced(context);
    if (widget.highlight case final to? when to != old.highlight) {
      still || old.highlight == null
          ? _lead.value = to.toDouble()
          : _lead.springTo(to.toDouble());
    }
    if (!moved || !entered) return;
    if (bars == 0) return enter(still: still);
    _reshape(bars, parts, still: still);
  }

  void _prepare({bool crossFade = false}) {
    final goal = widget.goal;
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    _columns = [for (final c in widget.columns) drawable(c)];
    final totals = [for (var i = 0; i < _columns.length; i++) _total(i)];
    final below = totals.any((t) => t < 0);
    _scale = ChartScale.fit([...totals, ?goal], low: below ? null : 0);
    final scaler = MediaQuery.textScalerOf(context);
    final lead = widget.highlight;
    _axes.renew(
      (size) => ChartFrame(
        size: size,
        scale: _scale,
        ink: _ink,
        bands: true,
        tops: [for (final t in totals) _scale.share(math.max(t, 0))],
        labels: widget.labels,
        format: widget.format,
        scaler: scaler,
        lane: ChartBubble.heightOf(scaler) + 5,
        highlight: lead,
        cap: lead == null || lead >= totals.length
            ? null
            : widget.format(totals[lead]),
        goal: goal == null
            ? null
            : '${widget.goalLabel ?? 'Goal'} ${widget.format(goal)}',
        goalAt: goal ?? 0,
      ),
      crossFade: crossFade,
    );
  }

  List<double> get _targets => [
    for (final c in _columns)
      for (final v in c) v / _scale.span,
    if (widget.goal case final goal?) _scale.share(goal),
  ];

  @override
  void enter({required bool still}) {
    if (_columns.isEmpty) return;
    final targets = _targets;
    if (still) return _lengths.place(targets);
    final parts = _parts;
    final bars = _columns.length;
    final step = staggerFor(bars);
    _lengths
      ..place([
        for (var i = 0; i < bars * parts; i++) 0,
        // The goal is there first: something to rise to.
        if (widget.goal != null) targets.last,
      ])
      ..aim(targets, delay: (i) => .1 + step * (i ~/ parts));
  }

  /// Takes the bars that are on screen to their new heights.
  void _reshape(int bars, int parts, {required bool still}) {
    final targets = _targets;
    final now = _columns.length;
    if (_lengths.length != targets.length || parts != _parts) {
      final goal = _lengths.length > bars * parts
          ? _lengths[bars * parts]
          : targets.last;
      final kept = [
        for (var p = 0; p < _parts; p++)
          p < parts
              ? resample([
                  for (var i = 0; i < bars; i++) _lengths[i * parts + p],
                ], now)
              : List.filled(now, 0.0),
      ];
      _lengths.place([
        for (var i = 0; i < now; i++)
          for (final part in kept) part[i],
        if (widget.goal != null) goal,
      ]);
      _said = math.min(_said, now - 1);
      if (_reading != null) _read(null);
    }
    still ? _lengths.place(targets) : _lengths.aim(targets);
  }

  void _read(int? mark) {
    final still = Motion.reduced(context);
    mark == null
        ? _readout.close(still: still)
        : _readout.open(mark.toDouble(), still: still);
    setState(() {
      _reading = mark;
      _said = mark ?? _said;
    });
    widget.onRead?.call(mark);
  }

  @override
  void dispose() {
    _lengths.dispose();
    _lead.dispose();
    _readout.dispose();
    _axes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_columns.isEmpty || _parts == 0) {
      return EmptyChart(
        height: widget.height,
        semanticLabel: widget.semanticLabel,
        text: widget.emptyText,
        onFloor: widget.onFloor,
      );
    }
    final lane = ChartBubble.heightOf(MediaQuery.textScalerOf(context));
    return ChartTouch(
      count: _columns.length,
      reading: _reading,
      markAt: (at) => _axes.frame(context.size!).nearest(at.dx),
      onRead: _read,
      onSelect: widget.onSelect,
      label: widget.semanticLabel,
      summary: widget.summary,
      describe: widget.describe,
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
                painter: _ColumnPainter(
                  axes: _axes,
                  ink: _ink,
                  colors: widget.colors ?? [_ink.mark],
                  bars: _columns.length,
                  parts: _parts,
                  lengths: _lengths,
                  lead: widget.highlight == null ? null : _lead,
                  readout: _readout,
                ),
              ),
            ),
            ChartBubble(
              readout: _readout,
              ink: _ink,
              value: _total(_said),
              format: widget.format,
              name: widget.nameOf(_said),
              anchor: (size) =>
                  Offset(_axes.frame(size).x(_readout.x.value), lane),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColumnPainter extends CustomPainter {
  _ColumnPainter({
    required this.axes,
    required this.ink,
    required this.colors,
    required this.bars,
    required this.parts,
    required this.lengths,
    required this.lead,
    required this.readout,
  }) : super(repaint: Listenable.merge([lengths, lead, readout.motion]));

  final ChartAxes axes;
  final ChartInk ink;
  final List<Color> colors;
  final int bars;
  final int parts;
  final SpringSet lengths;
  final Animation<double>? lead;
  final Readout readout;

  static const _gap = 2.0;
  static const _corner = 4.0;
  static const _widest = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = axes.frame(size);
    if (lengths.isEmpty) return frame.paintGrid(canvas);

    final zero = frame.scale.share(0);
    final read = readout.shown;
    final lead = this.lead;
    final cap = lead == null
        ? Rect.zero
        : frame.capRect(lead.value, _top(frame, zero, lead.value));
    final goal = lengths.length > bars * parts ? lengths[bars * parts] : null;
    final gap = read < .5 ? cap.inflate(3) : Rect.zero;
    frame.paintGrid(canvas, goal: goal, cap: gap);

    final width = math.min(
      _widest,
      math.max(1.5, math.min(frame.step * .62, frame.step - _gap)),
    );
    final paint = Paint();
    for (var i = 0; i < bars; i++) {
      final near = _near(readout.x.value, i) * read;
      final leads = lead == null ? 1.0 : _near(lead.value, i);
      _paintBar(
        canvas,
        frame,
        i,
        base: frame.y(zero),
        width: width * (1 + .14 * near),
        strength: leads * (1 - read) + near,
        paint: paint,
      );
    }
    if (goal != null) frame.paintGoal(canvas, goal, 1, cap: gap);
    if (read > 0) {
      frame.paintPole(
        canvas,
        frame.x(readout.x.value),
        _top(frame, zero, readout.x.value) - 3,
        alpha: read,
        goal: goal,
      );
    }
    if (lead != null) frame.paintCap(canvas, cap, (1 - read) * _risen(lead));
  }

  /// How far the leading bar has come up. Its number only shows on top of a
  /// real bar.
  double _risen(Animation<double> lead) {
    final bar = lead.value.round().clamp(0, bars - 1);
    final target = lengths.target(bar * parts).abs();
    if (target == 0) return 1;
    return (_length(bar).abs() / target * 2 - .5).clamp(0.0, 1.0);
  }

  /// 1 on bar [i], fading to 0 at its neighbours.
  static double _near(double at, int i) => math.max(0, 1 - (at - i).abs());

  double _length(int bar) {
    var sum = 0.0;
    for (var p = 0; p < parts; p++) {
      sum += lengths[bar * parts + p];
    }
    return sum;
  }

  /// Top of the bar at [index], or a place between two tops.
  double _top(ChartFrame frame, double zero, double index) {
    final low = index.floor().clamp(0, bars - 1);
    final high = math.min(low + 1, bars - 1);
    final a = math.max(0.0, _length(low));
    final b = math.max(0.0, _length(high));
    return frame.y(zero + a + (b - a) * (index - low).clamp(0, 1));
  }

  void _paintBar(
    Canvas canvas,
    ChartFrame frame,
    int bar, {
    required double base,
    required double width,
    required double strength,
    required Paint paint,
  }) {
    final x = frame.x(bar.toDouble());
    var last = -1;
    for (var p = 0; p < parts; p++) {
      if (lengths[bar * parts + p].abs() * frame.plot.height > .3) last = p;
    }
    var from = base;
    for (var p = 0; p <= last; p++) {
      final length = lengths[bar * parts + p] * frame.plot.height;
      if (length.abs() <= .3) continue;
      final to = from - length;
      final up = length > 0;
      // Parts give up a pixel each where they touch.
      final near = from == base ? from : from - (up ? 1 : -1);
      final far = p == last ? to : to + (up ? 1 : -1);
      final rect = Rect.fromLTRB(
        x - width / 2,
        math.min(near, far),
        x + width / 2,
        math.max(near, far),
      );
      final round = Radius.circular(
        p == last ? math.min(_corner, math.min(width / 2, rect.height)) : 0,
      );
      final color = colors[p];
      paint.color = Color.lerp(ink.quiet(color), color, strength)!;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: up ? round : Radius.zero,
          topRight: up ? round : Radius.zero,
          bottomLeft: up ? Radius.zero : round,
          bottomRight: up ? Radius.zero : round,
        ),
        paint,
      );
      from = to;
    }
  }

  @override
  bool shouldRepaint(_ColumnPainter old) => true;
}
