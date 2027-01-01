import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import 'chart_axes.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_scale.dart';
import 'chart_words.dart';

/// Upright bars on one baseline, each made of one or more parts.
///
/// The shared body of `BarChart` and `StackedBars`. Use those instead: they
/// handle having no data.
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
    required this.semanticLabel,
    this.colors,
    this.highlight,
    this.goal,
    this.goalLabel,
    this.onRead,
    this.onSelect,
  });

  /// One list per bar, with its parts from the bottom up. At least one bar, and
  /// all with the same number of parts.
  final List<List<double>> columns;
  final List<String> labels;
  final double height;
  final ChartFormat format;
  final String Function(int column) nameOf;

  /// One bar in words, and the whole chart in words.
  final String Function(int column) describe;
  final String summary;
  final bool onFloor;
  final String semanticLabel;

  /// One colour per part. A single part takes the plate colour.
  final List<Color>? colors;

  /// The bar the chart is about. The others step back.
  final int? highlight;
  final double? goal;
  final String? goalLabel;

  /// Called with the bar being read, and with null when the reading is over.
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
    value: (_highlight ?? 0).toDouble(),
  );
  late final _readout = Readout(this);
  late final _axes = ChartAxes(this);

  late ChartInk _ink;
  late List<double> _totals;
  late ChartScale _scale;
  int? _reading;

  /// The bar in the bubble. Stays while the bubble fades.
  int _said = 0;

  int get _bars => widget.columns.length;
  int get _parts => widget.columns.first.length;

  /// The highlight, if there is such a bar.
  int? get _highlight => switch (widget.highlight) {
    final i? when i >= 0 && i < _bars => i,
    _ => null,
  };

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(ColumnChart old) {
    super.didUpdateWidget(old);
    final still = Motion.reduced(context);
    final sameBars = old.columns.length == _bars;
    final moved =
        old.goal != widget.goal ||
        !sameBars ||
        Iterable<int>.generate(_bars)
            .any((i) => !listEquals(old.columns[i], widget.columns[i]));
    _prepare(crossFade: moved && !still);
    if (_highlight case final to? when to != old.highlight) {
      // Slides to another bar, but not to one of a different set.
      still || old.highlight == null || !sameBars
          ? _lead.value = to.toDouble()
          : _lead.springTo(to.toDouble());
    }
    if (moved && entered) _reshape(old, still: still);
  }

  void _prepare({bool crossFade = false}) {
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    _totals = [
      for (final column in widget.columns) column.fold(0, (sum, v) => sum + v),
    ];
    final goal = widget.goal;
    _scale = ChartScale.fit([
      ..._totals,
      ?goal,
    ], low: _totals.any((t) => t < 0) ? null : 0);
    final scaler = MediaQuery.textScalerOf(context);
    final lead = _highlight;
    _axes.renew(
      (size) => ChartFrame(
        size: size,
        scale: _scale,
        ink: _ink,
        bands: true,
        tops: [for (final t in _totals) _scale.share(math.max(t, 0))],
        labels: widget.labels,
        format: widget.format,
        scaler: scaler,
        lane: ChartBubble.heightOf(scaler),
        highlight: lead,
        cap: lead == null ? null : widget.format(_totals[lead]),
        goal: goal == null
            ? null
            : (
                text: goalText(widget.goalLabel, widget.format(goal)),
                value: goal,
              ),
      ),
      crossFade: crossFade,
    );
  }

  List<double> get _targets => [
    for (final column in widget.columns)
      for (final v in column) v / _scale.span,
    if (widget.goal case final goal?) _scale.share(goal),
  ];

  @override
  void enter({required bool still}) {
    final targets = _targets;
    if (still) return _lengths.place(targets);
    final step = staggerFor(_bars);
    _lengths
      ..place([
        for (var i = 0; i < _bars * _parts; i++) 0,
        // The goal is there first: something to rise to.
        if (widget.goal != null) targets.last,
      ])
      ..aim(targets, delay: (i) => .1 + step * (i ~/ _parts));
  }

  /// Takes the bars that are on screen to their new heights.
  void _reshape(ColumnChart old, {required bool still}) {
    final targets = _targets;
    final bars = old.columns.length;
    final parts = old.columns.first.length;
    if (bars != _bars || parts != _parts || _lengths.length != targets.length) {
      final goal = old.goal == null ? targets.last : _lengths[bars * parts];
      // More or fewer bars: keep the skyline and let it settle into the new one.
      final skyline = [
        for (var p = 0; p < _parts; p++)
          resample([
            for (var i = 0; i < bars; i++)
              p < parts ? _lengths[i * parts + p] : 0,
          ], _bars),
      ];
      _lengths.place([
        for (var i = 0; i < _bars; i++)
          for (final part in skyline) part[i],
        if (widget.goal != null) goal,
      ]);
    }
    if (_said >= _bars) _said = _bars - 1;
    if (_reading case final reading? when reading >= _bars) {
      _reading = null;
      _readout.close(still: still);
    }
    still ? _lengths.place(targets) : _lengths.aim(targets);
  }

  void _read(int? bar) {
    final still = Motion.reduced(context);
    bar == null
        ? _readout.close(still: still)
        : _readout.open(bar.toDouble(), still: still);
    setState(() {
      _reading = bar;
      _said = bar ?? _said;
    });
    widget.onRead?.call(bar);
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
    final lane = ChartBubble.heightOf(MediaQuery.textScalerOf(context));
    return ChartTouch(
      count: _bars,
      reading: _reading,
      markAt: (at) => _axes.frame(context.size!).nearest(at.dx),
      onRead: _read,
      onSelect: widget.onSelect,
      label: widget.semanticLabel,
      summary: widget.summary,
      describe: widget.describe,
      child: ChartStack(
        height: widget.height,
        axes: _axes,
        marks: _ColumnPainter(
          axes: _axes,
          ink: _ink,
          colors: widget.colors ?? [_ink.mark],
          bars: _bars,
          parts: _parts,
          lengths: _lengths,
          highlight: _highlight,
          lead: _lead,
          readout: _readout,
        ),
        bubble: ChartBubble(
          readout: _readout,
          ink: _ink,
          value: _totals[_said],
          format: widget.format,
          name: widget.nameOf(_said),
          anchor: (size) => (
            at: Offset(_axes.frame(size).x(_readout.x.value), lane),
            side: 0,
          ),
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
    required this.highlight,
    required this.lead,
    required this.readout,
  }) : super(
         repaint: Listenable.merge([lengths, lead, axes.fade, readout.motion]),
       );

  final ChartAxes axes;
  final ChartInk ink;
  final List<Color> colors;
  final int bars;
  final int parts;
  final SpringSet lengths;
  final int? highlight;

  /// Where the highlight is on its way to [highlight].
  final Animation<double> lead;
  final Readout readout;

  static const _gap = 2.0;
  static const _corner = 4.0;
  static const _widest = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = axes.frame(size);
    if (lengths.isEmpty) return frame.paintGrid(canvas);
    final read = readout.shown;
    final goal = lengths.length > bars * parts ? lengths[bars * parts] : null;
    final (words, alpha) = axes.words(size);
    final cap = _capRect(frame, words);
    // The number on the highlighted bar makes way for the value bubble.
    final gap = read < .5 ? cap.inflate(3) : Rect.zero;
    final note = goal == null ? Rect.zero : words.goalRect(goal);
    frame.paintGrid(canvas, gaps: [gap, note]);

    final width = math.min(
      _widest,
      math.max(1.5, math.min(frame.step * .62, frame.step - _gap)),
    );
    final paint = Paint();
    for (var bar = 0; bar < bars; bar++) {
      final near = _near(readout.x.value, bar) * read;
      final leads = highlight == null ? 1.0 : _near(lead.value, bar);
      _paintBar(
        canvas,
        frame,
        bar,
        width: width * (1 + .14 * near),
        strength: leads * (1 - read) + near,
        paint: paint,
      );
    }

    if (goal != null) {
      frame.paintGoalLine(canvas, goal, cap: gap);
      words.paintGoalText(canvas, goal, alpha: alpha);
    }
    if (read > 0) {
      frame.paintPole(
        canvas,
        frame.x(readout.x.value),
        _top(frame, readout.x.value) - 3,
        alpha: read,
        gap: note,
      );
    }
    // A new number comes with its bar. An old one just goes.
    final there = switch (highlight) {
      final bar? when words == frame => _near(lead.value, bar) * _risen(bar),
      _ => 1.0,
    };
    words.paintCap(canvas, cap, (1 - read) * alpha * there);
  }

  /// Where the number in [words] goes: on top of the bar that is now where its
  /// own bar is, or was.
  Rect _capRect(ChartFrame frame, ChartFrame words) {
    final bar = words.highlight?.toDouble();
    if (bar == null) return Rect.zero;
    final under = frame.nearest(words.x(bar)).toDouble();
    return words.capRect(bar, _top(frame, under));
  }

  /// 1 on [bar], fading to 0 at its neighbours.
  static double _near(double at, int bar) => math.max(0, 1 - (at - bar).abs());

  /// Length of one part in pixels, downwards when negative.
  ///
  /// Bars that only go up don't swing below the baseline when they shrink, and
  /// a whole bar is never too short to see.
  double _length(ChartFrame frame, int bar, int part) {
    final share = lengths[bar * parts + part];
    final length = frame.scale.low < 0 ? share : math.max(0.0, share);
    final pixels = length * frame.plot.height;
    return parts > 1 || pixels == 0
        ? pixels
        : pixels.sign * math.max(2, pixels.abs());
  }

  double _total(ChartFrame frame, int bar) {
    var sum = 0.0;
    for (var part = 0; part < parts; part++) {
      sum += _length(frame, bar, part);
    }
    return sum;
  }

  /// Top of the bar at [index], or a place between two tops.
  double _top(ChartFrame frame, double index) {
    final low = index.floor().clamp(0, bars - 1);
    final high = math.min(low + 1, bars - 1);
    final a = math.max(0.0, _total(frame, low));
    final b = math.max(0.0, _total(frame, high));
    return frame.zero - a - (b - a) * (index - low).clamp(0, 1);
  }

  /// How far [bar] has come up, from 0 to 1. Its number waits for most of it.
  double _risen(int bar) {
    var now = 0.0;
    var end = 0.0;
    for (var i = bar * parts; i < (bar + 1) * parts; i++) {
      now += lengths[i];
      end += lengths.target(i);
    }
    return end == 0 ? 1 : (now / end * 2 - .5).clamp(0.0, 1.0);
  }

  void _paintBar(
    Canvas canvas,
    ChartFrame frame,
    int bar, {
    required double width,
    required double strength,
    required Paint paint,
  }) {
    final left = frame.x(bar.toDouble()) - width / 2;
    final seen = [
      for (var part = 0; part < parts; part++)
        if (_length(frame, bar, part).abs() > .3) part,
    ];
    var from = frame.zero;
    for (final part in seen) {
      final length = _length(frame, bar, part);
      final down = length < 0;
      final to = from - length;
      // Parts give up a pixel each where they touch.
      final near = part == seen.first ? from : from - length.sign;
      final far = part == seen.last ? to : to + length.sign;
      final rect = Rect.fromLTRB(
        left,
        math.min(near, far),
        left + width,
        math.max(near, far),
      );
      final round = Radius.circular(
        part == seen.last
            ? math.min(_corner, math.min(width / 2, rect.height))
            : 0,
      );
      final color = colors[part];
      paint.color = Color.lerp(ink.quiet(color), color, strength)!;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: down ? Radius.zero : round,
          topRight: down ? Radius.zero : round,
          bottomLeft: down ? round : Radius.zero,
          bottomRight: down ? round : Radius.zero,
        ),
        paint,
      );
      from = to;
    }
  }

  @override
  bool shouldRepaint(_ColumnPainter old) => true;
}
