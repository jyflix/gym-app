import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../motion/springs.dart';
import '../theme/type.dart';
import 'chart_axes.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'chart_reading.dart';

/// How many steps of colour a grid uses. Few enough to tell apart, and to match
/// with the key.
const heatSteps = 5;

/// The step for [v] when [most] is the strongest: 0 for nothing, then 1 to
/// [heatSteps].
double heatStep(double v, double most) => v <= 0 || most <= 0
    ? 0
    : (v / most * heatSteps).ceil().clamp(1, heatSteps).toDouble();

/// A value per cell, shown as strength of one colour.
///
/// The shared body of `HourHeatmap` and `CalendarHeat`. Use those instead.
class CellGrid extends StatefulWidget {
  const CellGrid({
    super.key,
    required this.rows,
    required this.columns,
    required this.values,
    required this.byColumn,
    required this.rowNames,
    required this.columnNames,
    required this.square,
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

  final int rows;
  final int columns;

  /// One per cell, in reading order. The last cells may be missing.
  final List<double> values;

  /// Reads down each column in turn, like a calendar. Otherwise along each row.
  /// Column names are on the side where reading starts.
  final bool byColumn;

  /// May be empty strings, to leave some out.
  final List<String> rowNames;
  final List<(int column, String name)> columnNames;

  /// Cells are square, and as wide as the room allows. Otherwise they have a
  /// fixed height.
  final bool square;

  /// When each cell appears, in steps from the first.
  final double Function(int row, int column) wave;
  final ChartFormat format;
  final String Function(int cell) nameOf;
  final String Function(int cell) describe;
  final String summary;
  final bool onFloor;
  final String semanticLabel;

  /// A cell with an outline, such as today.
  final int? ringed;

  /// The most square columns that fit in [width] without getting too small to
  /// tell apart.
  static int columnsIn(double width, TextScaler scaler) =>
      math.max(1, (width - scaler.scale(34)) ~/ 10.5);

  /// What the lightest and the darkest cell mean. Shown above the grid.
  final (String low, String high)? keyWords;

  /// A line above the grid, in place of the key.
  final String caption;

  (int row, int column) placeOf(int cell) => byColumn
      ? (cell % rows, cell ~/ rows)
      : (cell ~/ columns, cell % columns);

  int? cellAt(int row, int column) {
    final cell = byColumn ? column * rows + row : row * columns + column;
    return cell < values.length ? cell : null;
  }

  @override
  State<CellGrid> createState() => _CellGridState();
}

class _CellGridState extends State<CellGrid>
    with TickerProviderStateMixin, ChartEntrance {
  late final _steps = SpringSet(this, mass: Mass.kg5);

  /// Size of every cell while the grid fills in.
  late final _sizes = SpringSet(this, mass: Mass.kg5);
  late final _readout = Readout(this);

  late ChartInk _ink;
  late _GridText _text;
  bool _prepared = false;
  int? _reading;
  int _said = 0;

  List<double> get _targets {
    final most = widget.values.fold(0.0, math.max);
    return [for (final v in widget.values) heatStep(v, most)];
  }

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
    final targets = _targets;
    if (_steps.length != targets.length) {
      _steps.place(targets);
      _sizes.place(List.filled(targets.length, 1));
      _said = 0;
      if (_reading != null) _read(null);
      return;
    }
    still ? _steps.place(targets) : _steps.aim(targets);
  }

  void _prepare() {
    if (_prepared) _text.dispose();
    _prepared = true;
    _ink = ChartInk.of(context, onFloor: widget.onFloor);
    _text = _GridText(
      grid: widget,
      ink: _ink,
      scaler: MediaQuery.textScalerOf(context),
    );
  }

  @override
  void enter({required bool still}) {
    final targets = _targets;
    _steps.place(targets);
    _sizes.place(List.filled(targets.length, still ? 1 : 0));
    if (still) return;
    final last = widget.wave(widget.rows - 1, widget.columns - 1);
    final step = math.min(.03, .6 / math.max(1, last));
    _sizes.aim(
      List.filled(targets.length, 1),
      delay: (i) {
        final (row, column) = widget.placeOf(i);
        return .08 + step * widget.wave(row, column);
      },
    );
  }

  void _read(int? cell) {
    final still = Motion.reduced(context);
    if (cell == null) {
      _readout.close(still: still);
    } else {
      final (row, column) = widget.placeOf(cell);
      _readout.open(column.toDouble(), toY: row.toDouble(), still: still);
    }
    setState(() {
      _reading = cell;
      _said = cell ?? _said;
    });
  }

  int? _cellAt(Offset at) {
    final (row, column) = _text.plan(context.size!.width).nearest(at);
    return widget.cellAt(row, column);
  }

  @override
  void dispose() {
    _steps.dispose();
    _sizes.dispose();
    _readout.dispose();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChartTouch(
    count: widget.values.length,
    reading: _reading,
    markAt: _cellAt,
    onRead: _read,
    label: widget.semanticLabel,
    summary: widget.summary,
    describe: widget.describe,
    child: CustomSingleChildLayout(
      delegate: _GridSize(_text),
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          CustomPaint(painter: _TextPainter(_text)),
          FadeTransition(
            opacity: ReverseAnimation(_readout.opacity),
            child: CustomPaint(painter: _HeadPainter(_text)),
          ),
          RepaintBoundary(
            child: CustomPaint(
              painter: _CellPainter(
                text: _text,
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
              final plan = _text.plan(size.width);
              final cell = plan.cell(_readout.y.value, _readout.x.value);
              return cell.topCenter - const Offset(0, _GridPlan.lift);
            },
          ),
        ],
      ),
    ),
  );
}

/// Where the cells are at one width.
class _GridPlan {
  const _GridPlan({
    required this.left,
    required this.top,
    required this.across,
    required this.down,
    required this.gap,
    required this.rows,
    required this.columns,
  });

  /// How far the bubble floats above its cell.
  static const lift = 9.0;

  final double left;
  final double top;

  /// From one cell to the next, gap included.
  final double across;
  final double down;
  final double gap;
  final int rows;
  final int columns;

  double get bottom => top + down * rows - gap;

  /// Row and column may be fractions, between cells.
  Rect cell(double row, double column) => Rect.fromLTWH(
    left + across * column,
    top + down * row,
    across - gap,
    down - gap,
  );

  (int row, int column) nearest(Offset at) => (
    ((at.dy - top) / down).floor().clamp(0, rows - 1),
    ((at.dx - left) / across).floor().clamp(0, columns - 1),
  );
}

/// Everything written around the grid, laid out once, and with it the room that
/// is left for cells.
class _GridText {
  _GridText({
    required this.grid,
    required this.ink,
    required TextScaler scaler,
  }) {
    TextPainter lay(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    rows = [for (final name in grid.rowNames) lay(name, ink.axisStyle)];
    columns = [
      for (final (at, name) in grid.columnNames) (at, lay(name, ink.axisStyle)),
    ];
    gutter = rows.fold(0.0, (w, t) => math.max(w, t.width)) + 9;
    line = lay('0', ink.axisStyle);
    final quiet = KType.caption.tint(ink.text);
    if (grid.keyWords case (final low, final high)?) {
      key = (lay(low, quiet), lay(high, quiet));
    }
    if (grid.caption.isNotEmpty) caption = lay(grid.caption, quiet);
    // The bubble has to fit above the first row, and so do the names.
    final names = grid.byColumn ? line.height + 6 : 0.0;
    final head = caption == null ? 0.0 : caption!.height + 7;
    lane = math.max(
      ChartBubble.heightOf(scaler) + _GridPlan.lift,
      head + names,
    );
  }

  final CellGrid grid;
  final ChartInk ink;

  /// Room above the grid.
  late final double lane;
  late final List<TextPainter> rows;
  late final List<(int column, TextPainter text)> columns;
  late final double gutter;

  /// Only measured, for the height of a line.
  late final TextPainter line;
  (TextPainter low, TextPainter high)? key;
  TextPainter? caption;

  static const _tallest = 28.0;

  _GridPlan plan(double width) {
    final gap = (width - gutter) / grid.columns < 14 ? 2.0 : 3.0;
    final across = (width - gutter + gap) / grid.columns;
    final pitch = grid.square ? math.min(across, _tallest) : across;
    return _GridPlan(
      left: gutter,
      top: lane,
      gap: gap,
      across: pitch,
      down: grid.square ? pitch : math.max(20, line.height + 5),
      rows: grid.rows,
      columns: grid.columns,
    );
  }

  double heightFor(double width) =>
      plan(width).bottom + (grid.byColumn ? 0 : line.height + 7);

  void dispose() {
    line.dispose();
    key?.$1.dispose();
    key?.$2.dispose();
    caption?.dispose();
    for (final t in rows) {
      t.dispose();
    }
    for (final (_, t) in columns) {
      t.dispose();
    }
  }
}

class _GridSize extends SingleChildLayoutDelegate {
  _GridSize(this.text);

  final _GridText text;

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

/// Names of rows and columns.
class _TextPainter extends CustomPainter {
  _TextPainter(this.text);

  final _GridText text;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = text.plan(size.width);
    for (final (i, name) in text.rows.indexed) {
      final middle = plan.cell(i.toDouble(), 0).center.dy;
      name.paint(canvas, Offset(0, middle - name.height / 2));
    }
    final y = text.grid.byColumn
        ? plan.top - text.line.height - 6
        : plan.bottom + 7;
    // A calendar would rather lose its first month than its last.
    final latest = text.grid.byColumn;
    Rect? last;
    for (final (column, name)
        in latest ? text.columns.reversed : text.columns) {
      final left = math.min(
        plan.cell(0, column.toDouble()).left,
        size.width - name.width,
      );
      final spot = Offset(left, y) & name.size;
      if (last != null && spot.inflate(4).overlaps(last.inflate(4))) continue;
      name.paint(canvas, spot.topLeft);
      last = spot;
    }
  }

  @override
  bool shouldRepaint(_TextPainter old) => old.text != text;
}

/// The line above the grid: a caption, or "Quiet", the steps of colour, "Busy".
class _HeadPainter extends CustomPainter {
  _HeadPainter(this.text);

  final _GridText text;

  @override
  void paint(Canvas canvas, Size size) {
    text.caption?.paint(canvas, Offset.zero);
    final key = text.key;
    if (key == null) return;
    final (low, high) = key;
    final middle = low.height / 2 + 2;
    low.paint(canvas, const Offset(0, 2));
    var x = low.width + 8;
    for (var step = 1; step <= heatSteps; step++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, middle - 5.5, 11, 11),
          const Radius.circular(3),
        ),
        Paint()..color = text.ink.heat(step / heatSteps),
      );
      x += 14;
    }
    high.paint(canvas, Offset(x + 5, 2));
  }

  @override
  bool shouldRepaint(_HeadPainter old) => old.text != text;
}

class _CellPainter extends CustomPainter {
  _CellPainter({
    required this.text,
    required this.steps,
    required this.sizes,
    required this.readout,
  }) : super(repaint: Listenable.merge([steps, sizes, readout.motion]));

  final _GridText text;
  final SpringSet steps;
  final SpringSet sizes;
  final Readout readout;

  late final _shades = [
    for (var i = 0; i <= heatSteps; i++) text.ink.heat(i / heatSteps),
  ];

  Color _shade(double step) {
    final low = step.floor().clamp(0, heatSteps);
    final part = step - low;
    if (part < .001 || low == heatSteps) return _shades[low];
    return Color.lerp(_shades[low], _shades[low + 1], part)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (steps.isEmpty) return;
    final grid = text.grid;
    final plan = text.plan(size.width);
    final round = Radius.circular(math.min(4, (plan.across - plan.gap) * .28));
    final paint = Paint();
    final read = readout.shown;
    for (var i = 0; i < steps.length; i++) {
      if (sizes[i] <= .02) continue;
      final (row, column) = grid.placeOf(i);
      final cell = plan.cell(row.toDouble(), column.toDouble());
      final scale = sizes[i];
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
    if (grid.ringed case final ringed?) {
      final (row, column) = grid.placeOf(ringed);
      _ring(
        canvas,
        plan.cell(row.toDouble(), column.toDouble()),
        round,
        width: 1.5,
        alpha: sizes[ringed].clamp(0.0, 1.0),
      );
    }
    if (read > 0) {
      _ring(
        canvas,
        plan.cell(readout.y.value, readout.x.value),
        round,
        width: 2.5,
        alpha: read,
      );
    }
  }

  void _ring(
    Canvas canvas,
    Rect cell,
    Radius round, {
    required double width,
    required double alpha,
  }) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      cell.inflate(1.5),
      round + const Radius.circular(1.5),
    ),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = text.ink.strong.withValues(alpha: alpha),
  );

  @override
  bool shouldRepaint(_CellPainter old) => true;
}
