import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import 'chart_data.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'chart_scale.dart';
import 'chart_words.dart';
import 'line_curve.dart';

/// The shape of a trend, small enough for a tile. No axes, and the last point
/// is marked.
///
/// It leaves touches to whatever it sits in.
class Sparkline extends StatefulWidget {
  const Sparkline({
    super.key,
    required this.values,
    this.height = 28,
    this.color,
    this.onFloor = false,
    this.format,
    this.semanticLabel = 'Trend',
  });

  final List<double> values;
  final double height;

  /// Defaults to the plate colour.
  final Color? color;

  /// Colours for the dark floor.
  final bool onFloor;

  /// Only used for screen readers: nothing is written in the picture.
  final ChartFormat? format;
  final String semanticLabel;

  @override
  State<Sparkline> createState() => _SparklineState();
}

class _SparklineState extends State<Sparkline>
    with TickerProviderStateMixin, ChartEntrance {
  late final _heights = SpringSet(this);
  late final _pen = AnimationController.unbounded(vsync: this, value: 0);

  List<double> get _targets {
    final values = drawable(widget.values);
    final least = values.reduce(math.min);
    final most = values.reduce(math.max);
    // A trend that never moves is a flat line through the middle.
    return [
      for (final v in values) most == least ? .5 : (v - least) / (most - least),
    ];
  }

  @override
  void enter({required bool still}) {
    if (widget.values.isEmpty) return;
    _heights.place(_targets);
    still ? _pen.value = 1 : _pen.animateWith(PenStroke(delay: .1, pace: .7));
  }

  @override
  void didUpdateWidget(Sparkline old) {
    super.didUpdateWidget(old);
    if (!entered || listEquals(old.values, widget.values)) return;
    final still = Motion.reduced(context);
    if (widget.values.isEmpty) return _heights.place(const []);
    if (_heights.isEmpty) return enter(still: still);
    final targets = _targets;
    if (_heights.length != targets.length) {
      _heights.place(
        resample([
          for (var i = 0; i < _heights.length; i++) _heights[i],
        ], targets.length),
      );
    }
    still ? _heights.place(targets) : _heights.aim(targets);
  }

  @override
  void dispose() {
    _heights.dispose();
    _pen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = ChartInk.of(context, onFloor: widget.onFloor);
    return Semantics(
      label: widget.semanticLabel,
      value: summarise(
        drawable(widget.values),
        format: widget.format ?? chartNumber,
        nameOf: (_) => '',
      ),
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(double.infinity, widget.height),
          painter: _SparkPainter(
            heights: _heights,
            pen: _pen,
            color: widget.color ?? ink.line,
            rest: ink.axis,
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.heights,
    required this.pen,
    required this.color,
    required this.rest,
  }) : super(repaint: Listenable.merge([heights, pen]));

  final SpringSet heights;
  final Animation<double> pen;
  final Color color;

  /// The flat line of an empty trend.
  final Color rest;

  static const _dot = 3.5;
  static const _inset = _dot + 1;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (heights.isEmpty) {
      final y = size.height / 2;
      canvas.drawLine(
        Offset(1, y),
        Offset(size.width - 1, y),
        stroke..color = rest,
      );
      return;
    }
    final drawn = pen.value;
    if (drawn <= 0) return;
    final n = heights.length;
    final room = size.height - _inset * 2;
    final width = size.width - 1 - _inset;
    final curve = LineCurve(
      left: n == 1 ? width : 1,
      step: n == 1 ? 0 : (width - 1) / (n - 1),
      heights: [for (var i = 0; i < n; i++) _inset + room * (1 - heights[i])],
    );
    final tip = curve.samples.at(curve.samples.length * drawn);
    if (n > 1) {
      // The past fades, so the eye lands on now.
      stroke.shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, 0),
        [color.withValues(alpha: .3), color],
        const [0, .85],
      );
      canvas.save();
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect((Offset.zero & size).inflate(4))
          ..addOval(Rect.fromCircle(center: tip, radius: _dot + 1.5)),
      );
      for (final part in curve.path.computeMetrics()) {
        canvas.drawPath(part.extractPath(0, part.length * drawn), stroke);
      }
      canvas.restore();
    }
    canvas.drawCircle(tip, _dot, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => true;
}
