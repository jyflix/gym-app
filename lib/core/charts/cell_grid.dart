import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import 'cell_layout.dart';
import 'chart_fade.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';
import 'chart_scale.dart';

/// A value per cell, shown as strength of one colour.
///
/// The shared body of `HourHeatmap` and `CalendarHeat`. Use those instead.
class CellGrid extends StatefulWidget {
  const CellGrid({
    super.key,
    required this.shape,
    required this.values,
    required this.rowNames,
    required this.columnNames,
    required this.wave,
    required this.format,
    required this.nameOf,
    required this.describe,
    required this.summary,
    required this.onFloor,
    required this.semanticLabel,
    this.ringed,
    this.keyWords,
    this.caption = '',
  });

  final CellShape shape;

  /// One per cell, in reading order. The last cells may be missing.
  final List<double> values;

  /// May be empty strings, to leave some out.
  final List<String> rowNames;
  final List<(int column, String name)> columnNames;

  /// When each cell appears, in steps from the first.
  final double Function(int row, int column) wave;
  final ChartFormat format;
  final String Function(int cell) nameOf;

  /// One cell in words, and the whole grid in words.
  final String Function(int cell) describe;
  final String summary;
  final bool onFloor;
  final String semanticLabel;

  /// A cell with an outline, such as today.
  final int? ringed;

  /// What the lightest and the darkest cell mean. Shown above the grid.
  final (String low, String high)? keyWords;

  /// A line above the grid, in place of the key.
  final String caption;

  @override
  State<CellGrid> createState() => _CellGridState();
}

class _CellGridState extends State<CellGrid>
    with TickerProviderStateMixin, ChartEntrance {
  /// Strength of every cell, in steps of colour.
  late final _steps = SpringSet(this, mass: Mass.kg5);

  /// Size of every cell while the grid fills in.
  late final _sizes = SpringSet(this, mass: Mass.kg5);
  late final _readout = Readout(this);

  late ChartInk _ink;
  CellText? _text;
  int? _reading;

  /// The cell in the bubble. Stays while the bubble fades.
  int _said = 0;

  int get _count => widget.values.length;

  List<double> get _targets {
    final most = widget.values.fold(0.0, math.max);
    return [for (final v in widget.values) _stepOf(v, most)];
  }

  /// 0 for nothing, then 1 to [_stepCount].
  static double _stepOf(double v, double most) => v <= 0
      ? 0
      : (v / most * _stepCount).ceil().clamp(1, _stepCount).toDouble();

  @override
  void didChangeDependencies() {
    _prepare();
    super.didChangeDependencies();
  }

  @override
  void didUpdateWidget(CellGrid old) {
    super.didUpdateWidget(old);
    _prepare();
    if (!entered || listEquals(old.values, widget.values)) return;
    final still = Motion.reduced(context);
    if (_steps.length != _count) {
      _steps.place(_targets);
      _sizes.place(List.filled(_count, 1));
      _said = 0;
      _reading = null;
      _readout.close(still: still);
      return;
    }
    still ? _steps.place(_targets) : _steps.aim(_targets);
  }

  void _prepare() {
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    _text?.dispose();
    _text = CellText(
      shape: widget.shape,
      ink: _ink,
      scaler: MediaQuery.textScalerOf(context),
      rowNames: widget.rowNames,
      columnNames: widget.columnNames,
      caption: widget.caption,
      keyWords: widget.keyWords,
    );
  }

  @override
  void enter({required bool still}) {
    _steps.place(_targets);
    final full = List.filled(_count, 1.0);
    if (still) return _sizes.place(full);
    double wave(int cell) {
      final (row, column) = widget.shape.placeOf(cell);
      return widget.wave(row, column);
    }

    final step = math.min(.03, .6 / math.max(1, wave(_count - 1)));
    _sizes
      ..place(List.filled(_count, 0))
      ..aim(full, delay: (cell) => .08 + step * wave(cell));
  }

  void _read(int? cell) {
    final still = Motion.reduced(context);
    if (cell == null) {
      _readout.close(still: still);
    } else {
      final (row, column) = widget.shape.placeOf(cell);
      _readout.open(column.toDouble(), toY: row.toDouble(), still: still);
    }
    setState(() {
      _reading = cell;
      _said = cell ?? _said;
    });
  }

  int? _cellAt(CellText text, Offset at) {
    final place = text.plan(context.size!.width).nearest(at);
    if (place == null) return null;
    final cell = widget.shape.cellAt(place.$1, place.$2);
    return cell < _count ? cell : null;
  }

  @override
  void dispose() {
    _steps.dispose();
    _sizes.dispose();
    _readout.dispose();
    _text?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = _text!;
    return ChartTouch(
      count: _count,
      reading: _reading,
      markAt: (at) => _cellAt(text, at),
      onRead: _read,
      label: widget.semanticLabel,
      summary: widget.summary,
      describe: widget.describe,
      child: CustomSingleChildLayout(
        delegate: _GridSize(text),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            CustomPaint(painter: _NamesPainter(text)),
            RepaintBoundary(
              child: CustomPaint(
                painter: _HeadPainter(text, _readout),
                foregroundPainter: _CellPainter(
                  text: text,
                  ringed: widget.ringed,
                  steps: _steps,
                  sizes: _sizes,
                  readout: _readout,
                ),
              ),
            ),
            ChartBubble(
              readout: _readout,
              ink: _ink,
              value: widget.values[_said],
              format: widget.format,
              name: widget.nameOf(_said),
              anchor: (size) {
                final plan = text.plan(size.width);
                final cell = plan.cell(_readout.y.value, _readout.x.value);
                return (
                  at: cell.topCenter.translate(0, -CellPlan.lift),
                  side: 0,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// How many steps of colour there are. Few enough to tell apart, and to find
/// back in the key.
const _stepCount = 5;

class _GridSize extends SingleChildLayoutDelegate {
  _GridSize(this.text);

  final CellText text;

  @override
  Size getSize(BoxConstraints constraints) {
    final width = constraints.hasBoundedWidth ? constraints.maxWidth : 320.0;
    return Size(width, text.heightFor(width));
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(getSize(constraints));

  @override
  bool shouldRelayout(_GridSize old) => old.text != text;
}

/// The names beside and below the grid.
class _NamesPainter extends CustomPainter {
  _NamesPainter(this.text);

  final CellText text;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = text.plan(size.width);
    for (final (row, name) in text.rows.indexed) {
      final middle = plan.cell(row.toDouble(), 0).center.dy;
      name.paint(canvas, Offset(0, middle - name.height / 2));
    }
    if (!text.shape.calendar) _paintColumnNames(canvas, text, size.width);
  }

  @override
  bool shouldRepaint(_NamesPainter old) => old.text != text;
}

/// Everything above the grid: a caption and the months of a calendar, or
/// "Quiet", the steps of colour, "Busy". A line makes way when the value bubble
/// comes over it.
class _HeadPainter extends CustomPainter {
  _HeadPainter(this.text, this.readout) : super(repaint: readout.motion);

  final CellText text;
  final Readout readout;

  static const _keyTop = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = text.plan(size.width);
    void line(double top, double height, VoidCallback draw) {
      final bottom = top + height;
      final cover = text.coverOf(bottom, plan, readout.y.value);
      paintFaded(
        canvas,
        Rect.fromLTRB(0, top, size.width, bottom).inflate(2),
        1 - cover * readout.shown,
        draw,
      );
    }

    if (text.caption case final caption?) {
      line(0, caption.height, () => caption.paint(canvas, Offset.zero));
    }
    if (text.key case (final low, _)?) {
      line(_keyTop, low.height, () => _paintKey(canvas));
    }
    if (text.shape.calendar && text.columns.isNotEmpty) {
      line(
        text.namesAt(plan),
        text.columns.first.$2.height,
        () => _paintColumnNames(canvas, text, size.width),
      );
    }
  }

  void _paintKey(Canvas canvas) {
    final (low, high) = text.key!;
    const swatch = 11.0;
    low.paint(canvas, const Offset(0, _keyTop));
    final top = _keyTop + (low.height - swatch) / 2;
    var x = low.width + 8;
    for (var step = 1; step <= _stepCount; step++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, top, swatch, swatch),
          const Radius.circular(3),
        ),
        Paint()..color = text.ink.heat(step / _stepCount),
      );
      x += swatch + 3;
    }
    high.paint(canvas, Offset(x + 5, _keyTop));
  }

  @override
  bool shouldRepaint(_HeadPainter old) => old.text != text;
}

/// Paints the names of columns that fit without touching.
void _paintColumnNames(Canvas canvas, CellText text, double width) {
  final plan = text.plan(width);
  final y = text.namesAt(plan);
  final all = [
    for (final (column, name) in text.columns)
      (
        Offset(
              math.min(
                plan.cell(0, column.toDouble()).left,
                width - name.width,
              ),
              y,
            ) &
            name.size,
        name,
      ),
  ];
  bool touch(Rect a, Rect b) => a.inflate(4).overlaps(b.inflate(4));
  var kept = <(Rect, TextPainter)>[];
  if (text.shape.calendar) {
    // Months are not evenly spaced. Starts at the end, because losing the first
    // month is better than losing the last.
    for (final name in all.reversed) {
      if (kept.isEmpty || !touch(name.$1, kept.last.$1)) kept.add(name);
    }
  } else {
    // Hours are, so every nth stays.
    for (var every = 1, fits = false; !fits; every++) {
      kept = [for (var i = 0; i < all.length; i += every) all[i]];
      fits = Iterable<int>.generate(math.max(0, kept.length - 1))
          .every((i) => !touch(kept[i].$1, kept[i + 1].$1));
    }
  }
  for (final (spot, name) in kept) {
    name.paint(canvas, spot.topLeft);
  }
}

class _CellPainter extends CustomPainter {
  _CellPainter({
    required this.text,
    required this.ringed,
    required this.steps,
    required this.sizes,
    required this.readout,
  }) : super(repaint: Listenable.merge([steps, sizes, readout.motion]));

  final CellText text;
  final int? ringed;
  final SpringSet steps;
  final SpringSet sizes;
  final Readout readout;

  late final _shades = [
    for (var i = 0; i <= _stepCount; i++) text.ink.heat(i / _stepCount),
  ];

  /// The colour for [step], which may be a fraction while it changes.
  Color _shade(double step) {
    final low = step.floor().clamp(0, _stepCount);
    final part = step - low;
    if (part < .001 || low == _stepCount) return _shades[low];
    return Color.lerp(_shades[low], _shades[low + 1], part)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final plan = text.plan(size.width);
    if (steps.isEmpty || plan.across <= plan.gap) return;
    final round = Radius.circular(plan.radius);
    final paint = Paint();
    for (var i = 0; i < steps.length; i++) {
      final scale = sizes[i];
      if (scale <= .02) continue;
      final cell = _cellOf(plan, i);
      paint.color = _shade(steps[i]);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: cell.center,
            width: cell.width * scale,
            height: cell.height * scale,
          ),
          round,
        ),
        paint,
      );
    }
    if (ringed case final ringed?) {
      final alpha = sizes[ringed].clamp(0.0, 1.0);
      _ring(canvas, _cellOf(plan, ringed), plan.radius, 1.5, alpha);
    }
    if (readout.shown > 0) {
      final cell = plan.cell(readout.y.value, readout.x.value);
      _ring(canvas, cell, plan.radius, 2.5, readout.shown);
    }
  }

  Rect _cellOf(CellPlan plan, int cell) {
    final (row, column) = text.shape.placeOf(cell);
    return plan.cell(row.toDouble(), column.toDouble());
  }

  void _ring(
    Canvas canvas,
    Rect cell,
    double radius,
    double width,
    double alpha,
  ) => canvas.drawRRect(
    RRect.fromRectAndRadius(cell.inflate(1.5), Radius.circular(radius + 1.5)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = text.ink.strong.withValues(alpha: alpha),
  );

  @override
  bool shouldRepaint(_CellPainter old) => true;
}
