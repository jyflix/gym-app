import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import '../theme/type.dart';
import 'chart_fade.dart';
import 'chart_ink.dart';
import 'chart_scale.dart';

/// The quiet half of a chart with a value axis: where the plot is, three
/// hairlines and their numbers, as many names along the bottom as fit, and a
/// dashed line for a goal.
///
/// Text is laid out once. Dispose it when the data, the size or the theme
/// change.
class ChartFrame {
  /// [tops] is the height of every mark as a share of the plot. [bands] is for
  /// bars, which stand in the middle of equal bands. Points run edge to edge.
  /// [lane] is the room the value bubble needs above it all.
  ChartFrame({
    required this.size,
    required this.scale,
    required this.ink,
    required this.bands,
    required List<double> tops,
    required List<String> labels,
    required ChartFormat format,
    required TextScaler scaler,
    required this.lane,
    this.highlight,
    String? cap,
    ({double value, String text})? goal,
  }) : count = tops.length {
    TextPainter lay(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();

    final quiet = ink.axisStyle;
    final firm = quiet.weight(650).tint(ink.strong);
    _ticks = [for (final t in scale.ticks) lay(format(t), quiet)];
    final gutter = _ticks.fold(0.0, (w, t) => math.max(w, t.width));
    final line = _ticks.first.height;
    final foot = labels.every((l) => l.isEmpty) ? line / 2 : line + 8;
    plot = Rect.fromLTRB(
      gutter + 8,
      // Keeps the bubble off the top number.
      lane + line / 2 + 1,
      size.width,
      size.height - foot,
    );
    if (bands) {
      step = plot.width / math.max(1, count);
      _first = plot.left + step / 2;
    } else {
      const start = 2.0;
      const end = 10.0;
      step = count < 2 ? 0 : (plot.width - start - end) / (count - 1);
      _first = count < 2 ? plot.center.dx : plot.left + start;
    }
    _pickNames(
      [
        for (final (i, l) in labels.take(count).indexed)
          if (l.isNotEmpty) i,
      ],
      lay: (i) => lay(labels[i], i == highlight ? firm : quiet),
      anchor: highlight,
    );
    if (cap != null) _cap = lay(cap, firm);
    if (goal != null) {
      final text = _goal = lay(goal.text, firm);
      _placeGoal(
        text.size,
        scale.share(goal.value),
        tops: tops,
        cap: highlight == null
            ? Rect.zero
            : capRect(highlight!.toDouble(), y(tops[highlight!])),
      );
    }
  }

  final Size size;
  final ChartScale scale;
  final ChartInk ink;
  final int count;
  final bool bands;
  final double lane;

  /// The mark with a firmer name, and maybe a number on top.
  final int? highlight;

  late final Rect plot;

  /// Distance between neighbours.
  late final double step;
  late final double _first;
  late final List<TextPainter> _ticks;
  final List<(double left, TextPainter text)> _names = [];
  TextPainter? _cap;
  TextPainter? _goal;

  /// Top left of the goal's text, measured from its line.
  Offset _goalSpot = Offset.zero;

  /// Whether the text had to go on top of the data.
  bool _goalCrowded = false;

  /// Centre of mark [index], which may be a fraction between two marks.
  double x(double index) => _first + step * index;

  /// Height of a [share] of the plot, in pixels from the top of the chart.
  double y(double share) => plot.bottom - plot.height * share;

  /// Height of the value zero, or of the bottom when zero is off the scale.
  double get zero => y(scale.share(0));

  /// The mark closest to [dx].
  int nearest(double dx) => step == 0
      ? 0
      : ((dx - _first) / step).round().clamp(0, math.max(0, count - 1)).toInt();

  /// Keeps every nth name for the smallest n that leaves air between them.
  ///
  /// Counts from [anchor], or from the last one, so that one always stays. Only
  /// lays out the names it tries.
  void _pickNames(
    List<int> named, {
    required TextPainter Function(int mark) lay,
    required int? anchor,
  }) {
    final laid = <int, TextPainter>{};
    final from = anchor != null && named.contains(anchor)
        ? named.indexOf(anchor)
        : named.length - 1;
    for (var every = 1; every <= named.length; every++) {
      _names.clear();
      var edge = double.negativeInfinity;
      var fits = true;
      for (var n = from % every; n < named.length && fits; n += every) {
        final text = laid[named[n]] ??= lay(named[n]);
        final room = math.max(0.0, size.width - text.width);
        final left = (x(named[n].toDouble()) - text.width / 2).clamp(0.0, room);
        fits = left >= edge;
        edge = left + text.width + 12;
        _names.add((left, text));
      }
      if (fits) break;
    }
    for (final text in laid.values) {
      if (!_names.any((n) => n.$2 == text)) text.dispose();
    }
  }

  /// Finds a place for the goal's text: above or below its line, at one of its
  /// ends, or further in when the data are in the way there.
  void _placeGoal(
    Size text,
    double share, {
    required List<double> tops,
    required Rect cap,
  }) {
    final line = y(share);
    final from = plot.left + 2;
    final to = math.max(from, plot.right - text.width);
    var least = double.infinity;
    for (final dy in [-text.height - 3, 4.0]) {
      for (var i = 0; i <= 12; i++) {
        final left = to - (to - from) * i / 12;
        final inside = i > 0 && i < 12;
        final spot = Offset(left, line + dy) & text;
        // Two texts on top of each other is the worst that can happen.
        final clash = spot.inflate(6).overlaps(cap);
        final crowd = _crowd(spot, tops) + (inside ? 4 : 0) + (clash ? 200 : 0);
        if (crowd < least) {
          least = crowd;
          _goalSpot = Offset(left, dy);
        }
      }
    }
    _goalCrowded = least > 8;
  }

  /// How badly the data get in the way of a text at [spot]: 0 when it is free.
  double _crowd(Rect spot, List<double> tops) {
    if (spot.top < 0 || spot.bottom > size.height) return 100;
    const air = 5;
    const samples = 8;
    var worst = 0.0;
    for (var i = 0; i <= samples && count > 0; i++) {
      final dx = spot.left + spot.width * i / samples;
      final at = step == 0
          ? 0.0
          : ((dx - _first) / step).clamp(0.0, count - 1.0);
      final low = at.floor();
      final high = math.min(low + 1, count - 1);
      // A bar is in the way from its top down, a line only where it passes.
      final reach = bands
          ? spot.bottom + 2 - y(tops[at.round()])
          : spot.height / 2 +
                air -
                (y(tops[low] + (tops[high] - tops[low]) * (at - low)) -
                        spot.center.dy)
                    .abs();
      // Touching the text is much worse than coming close to it.
      worst = math.max(worst, reach > air ? 20 + reach : reach);
    }
    return worst;
  }

  /// The goal's text and some air, with its line at a [share] of the plot. As
  /// much of it as is [drawn].
  Rect goalRect(double share, {double drawn = 1}) {
    final text = _goal;
    if (text == null) return Rect.zero;
    final spot = (_goalSpot + Offset(0, y(share)) & text.size).inflate(3);
    final end = plot.left + plot.width * drawn;
    return end < spot.left
        ? Rect.zero
        : Rect.fromLTRB(
            spot.left,
            spot.top,
            math.min(spot.right, end),
            spot.bottom,
          );
  }

  /// Paints the hairlines, except behind the texts in [gaps]. Zero is a little
  /// firmer.
  void paintGrid(Canvas canvas, {List<Rect> gaps = const []}) {
    final line = Paint()..strokeWidth = 1;
    final base = scale.low < 0 ? 0 : scale.low;
    for (final tick in scale.ticks) {
      line.color = tick == base ? ink.axis : ink.grid;
      _drawAcross(
        canvas,
        y(scale.share(tick)).floorToDouble() + .5,
        line,
        gaps: gaps,
      );
    }
  }

  /// A line over the whole plot, except behind [gaps].
  void _drawAcross(
    Canvas canvas,
    double dy,
    Paint line, {
    required List<Rect> gaps,
  }) {
    final inTheWay = [
      for (final g in gaps)
        if (dy > g.top && dy < g.bottom) g,
    ]..sort((a, b) => a.left.compareTo(b.left));
    var from = plot.left;
    for (final g in inTheWay) {
      if (g.left > from) {
        canvas.drawLine(Offset(from, dy), Offset(g.left, dy), line);
      }
      from = math.max(from, g.right);
    }
    if (from < plot.right) {
      canvas.drawLine(Offset(from, dy), Offset(plot.right, dy), line);
    }
  }

  void paintText(Canvas canvas) {
    for (final (i, tick) in _ticks.indexed) {
      final dy = y(scale.share(scale.ticks[i]));
      tick.paint(
        canvas,
        Offset(plot.left - 8 - tick.width, dy - tick.height / 2),
      );
    }
    for (final (left, text) in _names) {
      text.paint(canvas, Offset(left, size.height - text.height));
    }
  }

  /// Paints a dashed line at a [share] of the plot, as far as it is [drawn]. It
  /// makes way for the number in [cap].
  void paintGoalLine(
    Canvas canvas,
    double share, {
    double drawn = 1,
    Rect cap = Rect.zero,
  }) {
    final dy = y(share);
    final end = plot.left + plot.width * drawn;
    final crossed = dy > cap.top && dy < cap.bottom;
    final line = Paint()
      ..color = ink.text
      ..strokeWidth = 1.5;
    for (var dx = plot.left; dx < end; dx += 10) {
      final to = math.min(dx + 6, end);
      if (crossed && dx < cap.right && to > cap.left) continue;
      canvas.drawLine(Offset(dx, dy), Offset(to, dy), line);
    }
  }

  /// Paints what the goal is, next to its line at [share].
  void paintGoalText(
    Canvas canvas,
    double share, {
    required double alpha,
    double drawn = 1,
  }) {
    final text = _goal;
    if (text == null) return;
    final spot = _goalSpot + Offset(0, y(share)) & text.size;
    final back = Rect.fromLTRB(
      spot.left - 4,
      spot.top - 1,
      spot.right + 4,
      spot.bottom + 1,
    );
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, plot.left + plot.width * drawn, size.height),
    );
    paintFaded(canvas, back, alpha, () {
      if (_goalCrowded) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(back, const Radius.circular(4)),
          Paint()..color = ink.ground.withValues(alpha: .92),
        );
      }
      text.paint(canvas, spot.topLeft);
    });
    canvas.restore();
  }

  /// An upright at [dx], from the value bubble down to [bottom]. It ties the
  /// bubble to its mark, and makes way for the text in [gap].
  void paintPole(
    Canvas canvas,
    double dx,
    double bottom, {
    required double alpha,
    Rect gap = Rect.zero,
  }) {
    final line = Paint()
      ..color = ink.strong.withValues(alpha: .4 * alpha)
      ..strokeWidth = 1.5;
    void draw(double from, double to) {
      if (to > from) canvas.drawLine(Offset(dx, from), Offset(dx, to), line);
    }

    if (dx < gap.left || dx > gap.right || gap.top > bottom) {
      return draw(lane, bottom);
    }
    draw(lane, gap.top);
    draw(gap.bottom, bottom);
  }

  /// Where the number on top of a bar goes, with the bar's top at [dy].
  Rect capRect(double index, double dy) {
    final text = _cap;
    if (text == null) return Rect.zero;
    final room = math.max(0.0, size.width - text.width);
    final left = (x(index) - text.width / 2).clamp(0.0, room);
    return Offset(left, dy - text.height - 3) & text.size;
  }

  void paintCap(Canvas canvas, Rect at, double alpha) => paintFaded(
    canvas,
    at.inflate(2),
    alpha,
    () => _cap?.paint(canvas, at.topLeft),
  );

  void dispose() {
    for (final t in _ticks) {
      t.dispose();
    }
    for (final (_, t) in _names) {
      t.dispose();
    }
    _cap?.dispose();
    _goal?.dispose();
  }
}

/// Keeps the [ChartFrame] of a chart. When the data change, the lines stay put,
/// the old words fade out and the new ones fade in.
class ChartAxes {
  ChartAxes(TickerProvider vsync)
    : fade = AnimationController(vsync: vsync, duration: Motion.base, value: 1);

  /// Goes from the old words, at 0, to the new ones, at 1.
  final AnimationController fade;
  ChartFrame Function(Size size)? _build;
  ChartFrame? _frame;
  ChartFrame? _old;

  /// Where the old words are gone, and the new ones start to come.
  static const _turn = .42;

  /// Starts over with a new frame. Call it when anything in it may be
  /// different.
  void renew(ChartFrame Function(Size size) build, {bool crossFade = false}) {
    if (crossFade && fade.value > _turn) {
      _old?.dispose();
      _old = _frame;
      // Words that were still on their way in turn back from where they are.
      fade.forward(from: (1 - fade.value) / (1 - _turn) * _turn);
    } else {
      _frame?.dispose();
    }
    _frame = null;
    _build = build;
  }

  /// The frame for a chart of this [size].
  ChartFrame frame(Size size) {
    if (_frame?.size != size) {
      _frame?.dispose();
      _frame = _build!(size);
    }
    return _frame!;
  }

  /// The frame whose words show at the moment, and how clearly. Old words go
  /// before new ones come: two texts on top of each other can't be read.
  (ChartFrame words, double alpha) words(Size size) {
    final now = frame(size);
    final t = fade.value;
    if (t > _turn) return (now, (t - _turn) / (1 - _turn));
    final old = _old;
    return old == null ? (now, 0) : (old, 1 - t / _turn);
  }

  void dispose() {
    fade.dispose();
    _frame?.dispose();
    _old?.dispose();
  }
}

/// Paints the numbers and names of a [ChartAxes].
class AxisTextPainter extends CustomPainter {
  AxisTextPainter(this.axes) : super(repaint: axes.fade);

  final ChartAxes axes;

  @override
  void paint(Canvas canvas, Size size) {
    final (words, alpha) = axes.words(size);
    paintFaded(
      canvas,
      (Offset.zero & size).inflate(8),
      alpha,
      () => words.paintText(canvas),
    );
  }

  @override
  bool shouldRepaint(AxisTextPainter old) => true;
}

/// The layers of a chart with a value axis: text, marks, and the value bubble.
/// Each repaints on its own.
class ChartStack extends StatelessWidget {
  const ChartStack({
    super.key,
    required this.height,
    required this.axes,
    required this.marks,
    required this.bubble,
  });

  final double height;
  final ChartAxes axes;

  /// Paints everything that moves.
  final CustomPainter marks;
  final Widget bubble;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        RepaintBoundary(child: CustomPaint(painter: AxisTextPainter(axes))),
        RepaintBoundary(child: CustomPaint(painter: marks)),
        bubble,
      ],
    ),
  );
}
