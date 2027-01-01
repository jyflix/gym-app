import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/springs.dart';
import '../theme/type.dart';
import 'chart_ink.dart';

/// Turns a value into text, such as `Fmt.moneyShort`.
typedef ChartFormat = String Function(double value);

/// How charts write numbers when nobody says otherwise: in full below 10,000,
/// short above.
String chartNumber(double v) {
  final a = v.abs();
  final text = a >= 10000
      ? Fmt.moneyShort(a).replaceFirst(Fmt.currency, '')
      : a == a.roundToDouble()
      ? Fmt.number(a)
      : Fmt.plain(a);
  return v < 0 ? '−$text' : text;
}

/// A value axis with three clean numbers: the bottom, the middle and the top.
///
/// Always three, at the same heights, so the lines behind a chart never move
/// when its data change.
@immutable
class ChartScale {
  const ChartScale._(this.low, this.high, {this.blank = false});

  /// Fits [values] as closely as round numbers allow.
  ///
  /// Starts at zero, unless the values sit far above it and hardly move. Body
  /// weight is like that: from zero it would look flat. [low] sets the bottom.
  factory ChartScale.fit(Iterable<double> values, {double? low}) {
    var least = double.infinity;
    var most = double.negativeInfinity;
    var whole = true;
    for (final v in values) {
      least = math.min(least, v);
      most = math.max(most, v);
      whole = whole && v == v.roundToDouble();
    }
    if (most == double.negativeInfinity || (least == 0 && most == 0)) {
      return ChartScale._(low ?? 0, (low ?? 0) + 1, blank: true);
    }
    if (low == null && least < 0) {
      // Zero gets a line of its own: in the middle, or at the top.
      final half = most > 0 ? math.max(-least, most) : -least / 2;
      final s = _clean(half, whole, (s) => s >= half);
      return most > 0 ? ChartScale._(-s, s) : ChartScale._(-s * 2, 0);
    }
    final reach = most - least;
    final zoomed = low == null && reach > 0 && reach < most * .3;
    final base = low ?? (zoomed ? least - reach * .12 : 0.0);
    final span = most - base;
    if (span <= 0) return ChartScale._(base, base + 1, blank: true);
    double floor(double s) => low ?? (base / s).floorToDouble() * s;
    final s = _clean(span / 2, whole, (s) => floor(s) + s * 2 >= most);
    return ChartScale._(floor(s), floor(s) + s * 2);
  }

  /// The smallest clean step, from about [size] up, that [fits].
  static double _clean(double size, bool whole, bool Function(double s) fits) {
    final start = math.pow(10, (math.log(size) / math.ln10).floor());
    for (var tens = start.toDouble(); ; tens *= 10) {
      for (final step in _steps) {
        final s = step * tens;
        if (whole && s != s.roundToDouble()) continue;
        // Forgives the last digit of a rounded double.
        if (fits(s * (1 + 1e-9))) return s;
      }
    }
  }

  static const _steps = [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 8.0];

  final double low;
  final double high;

  /// True when there is nothing to measure: only the baseline gets a number.
  final bool blank;

  List<double> get ticks => blank ? [low] : [low, (low + high) / 2, high];

  double get span => high - low;

  /// Height of [v] as a share of the plot, kept inside it.
  double share(double v) => ((v - low) / span).clamp(0.0, 1.0);
}

/// The quiet half of a chart with a value axis: where the plot is, three
/// hairlines and their numbers, as many names along the bottom as fit, and a
/// dashed line for a goal.
///
/// Text is laid out once. Dispose it when the data, the size or the theme
/// change.
class ChartFrame {
  /// [tops] is the height of every mark as a share of the plot. [bands] is for
  /// bars, which stand in the middle of equal bands. Points run edge to edge.
  ChartFrame({
    required this.size,
    required this.scale,
    required this.ink,
    required this.bands,
    required List<double> tops,
    required List<String> labels,
    required ChartFormat format,
    required TextScaler scaler,
    required double lane,
    int? highlight,
    String? cap,
    String? goal,
    double goalAt = 0,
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
      math.max(lane, line / 2),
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
    _pickNames([
      for (final (i, l) in labels.take(count).indexed)
        if (l.isNotEmpty) (i, lay(l, i == highlight ? firm : quiet)),
    ], highlight ?? count - 1);
    if (cap != null) _cap = lay(cap, firm);
    if (goal != null) {
      _goal = lay(goal, firm);
      _placeGoal(_goal!.size, scale.share(goalAt), tops);
    }
  }

  final Size size;
  final ChartScale scale;
  final ChartInk ink;
  final int count;
  final bool bands;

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

  /// The mark closest to [dx].
  int nearest(double dx) => step == 0
      ? 0
      : ((dx - _first) / step).round().clamp(0, math.max(0, count - 1)).toInt();

  /// Keeps every nth name, counting from [anchor], for the smallest n that
  /// leaves air between neighbours.
  void _pickNames(List<(int, TextPainter)> all, int anchor) {
    for (var every = 1; every <= math.max(1, count); every++) {
      _names.clear();
      var edge = double.negativeInfinity;
      var fits = true;
      for (final (i, text) in all) {
        if ((i - anchor) % every != 0) continue;
        final room = math.max(0.0, size.width - text.width);
        final left = (x(i.toDouble()) - text.width / 2).clamp(0.0, room);
        fits = fits && left >= edge;
        edge = left + text.width + 12;
        _names.add((left, text));
      }
      if (fits) break;
    }
    for (final (_, text) in all) {
      if (!_names.any((n) => n.$2 == text)) text.dispose();
    }
  }

  /// Finds a place for the goal's text: above or below its line, at one of its
  /// ends, or further in when the data are in the way there.
  void _placeGoal(Size text, double share, List<double> tops) {
    final line = y(share);
    final from = plot.left + 2;
    final to = math.max(from, plot.right - text.width);
    var least = double.infinity;
    for (final dy in [-text.height - 3, 4.0]) {
      for (var i = 0; i <= 12; i++) {
        final left = to - (to - from) * i / 12;
        final inside = i > 0 && i < 12;
        final spot = Offset(left, line + dy) & text;
        final crowd = _crowd(spot, tops) + (inside ? 4 : 0);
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

  /// The goal's text, with its line at a [share] of the plot.
  Rect _goalRect(double share) => switch (_goal) {
    null => Rect.zero,
    final text => (_goalSpot + Offset(0, y(share)) & text.size).inflate(3),
  };

  /// Paints the hairlines, with a gap wherever there is text in front. Zero is
  /// a little firmer.
  void paintGrid(Canvas canvas, {double? goal, Rect cap = Rect.zero}) {
    final line = Paint()..strokeWidth = 1;
    final base = scale.low < 0 ? 0 : scale.low;
    for (final tick in scale.ticks) {
      line.color = tick == base ? ink.axis : ink.grid;
      _drawAcross(
        canvas,
        y(scale.share(tick)).floorToDouble() + .5,
        line,
        gaps: [cap, if (goal != null) _goalRect(goal)],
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

  /// Paints the goal line at a [share] of the plot, as far as it is [drawn].
  /// It makes way for [cap].
  void paintGoal(
    Canvas canvas,
    double share,
    double drawn, {
    Rect cap = Rect.zero,
  }) {
    final text = _goal;
    if (text == null) return;
    final dy = y(share);
    final line = Paint()
      ..color = ink.text
      ..strokeWidth = 1.5;
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(0, 0, plot.left + plot.width * drawn, size.height),
    );
    final crossed = dy > cap.top && dy < cap.bottom;
    for (var dx = plot.left; dx < plot.right; dx += 10) {
      final end = math.min(dx + 6, plot.right);
      if (crossed && dx < cap.right && end > cap.left) continue;
      canvas.drawLine(Offset(dx, dy), Offset(end, dy), line);
    }
    final spot = _goalSpot + Offset(0, dy) & text.size;
    if (_goalCrowded) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(
            spot.left - 4,
            spot.top - 1,
            spot.right + 4,
            spot.bottom + 1,
          ),
          const Radius.circular(4),
        ),
        Paint()..color = ink.ground.withValues(alpha: .92),
      );
    }
    text.paint(canvas, spot.topLeft);
    canvas.restore();
  }

  /// An upright at [dx], from the value bubble down to [bottom]. It ties the
  /// bubble to its mark, and makes way for the goal's text.
  void paintPole(
    Canvas canvas,
    double dx,
    double bottom, {
    required double alpha,
    double? goal,
  }) {
    final line = Paint()
      ..color = ink.strong.withValues(alpha: .4 * alpha)
      ..strokeWidth = 1.5;
    void draw(double from, double to) {
      if (to > from) canvas.drawLine(Offset(dx, from), Offset(dx, to), line);
    }

    final top = plot.top - 5;
    final spot = goal == null ? Rect.zero : _goalRect(goal);
    if (dx < spot.left || dx > spot.right || spot.top > bottom) {
      return draw(top, bottom);
    }
    draw(top, spot.top);
    draw(spot.bottom, bottom);
  }

  /// Where the number on top of a bar goes, with the bar's top at [dy].
  Rect capRect(double index, double dy) {
    final text = _cap;
    if (text == null) return Rect.zero;
    final room = math.max(0.0, size.width - text.width);
    final left = (x(index) - text.width / 2).clamp(0.0, room);
    return Offset(left, dy - text.height - 3) & text.size;
  }

  void paintCap(Canvas canvas, Rect at, double alpha) {
    if (alpha <= 0) return;
    if (alpha < 1) {
      canvas.saveLayer(
        at.inflate(2),
        Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
      );
    }
    _cap?.paint(canvas, at.topLeft);
    if (alpha < 1) canvas.restore();
  }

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

/// Keeps the [ChartFrame] of a chart. When the data change, the lines stay put
/// and the old numbers fade into the new ones.
class ChartAxes {
  ChartAxes(TickerProvider vsync)
    : fade = AnimationController(vsync: vsync, duration: Motion.base, value: 1);

  final AnimationController fade;
  ChartFrame Function(Size size)? _build;
  ChartFrame? _frame;
  ChartFrame? _old;

  /// Starts over with a new frame. Call it when anything in it may be
  /// different.
  void renew(ChartFrame Function(Size size) build, {bool crossFade = false}) {
    _old?.dispose();
    _old = null;
    if (crossFade) {
      _old = _frame;
      fade.forward(from: 0);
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

  void dispose() {
    fade.dispose();
    _frame?.dispose();
    _old?.dispose();
  }
}

/// Paints the text of a [ChartAxes].
class AxisTextPainter extends CustomPainter {
  AxisTextPainter(this.axes) : super(repaint: axes.fade);

  final ChartAxes axes;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = axes.frame(size);
    final t = axes.fade.value;
    if (t == 1) return frame.paintText(canvas);
    void faded(ChartFrame frame, double alpha) {
      canvas.saveLayer(
        (Offset.zero & size).inflate(8),
        Paint()..color = Color.fromRGBO(0, 0, 0, alpha),
      );
      frame.paintText(canvas);
      canvas.restore();
    }

    if (axes._old case final old?) faded(old, 1 - t);
    faded(frame, t);
  }

  @override
  bool shouldRepaint(AxisTextPainter old) => true;
}
