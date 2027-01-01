import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/type.dart';
import 'chart_ink.dart';
import 'chart_reading.dart';

/// The shape of a grid of cells, and the order they are read in.
@immutable
class CellShape {
  /// Reads down each week in turn. Cells are square, with names on top.
  const CellShape.calendar({required int weeks})
    : this._(rows: 7, columns: weeks, calendar: true);

  /// Reads along each row. Cells have one height, with names below.
  const CellShape.table({required int rows, required int columns})
    : this._(rows: rows, columns: columns, calendar: false);

  const CellShape._({
    required this.rows,
    required this.columns,
    required this.calendar,
  });

  final int rows;
  final int columns;
  final bool calendar;

  (int row, int column) placeOf(int cell) => calendar
      ? (cell % rows, cell ~/ rows)
      : (cell ~/ columns, cell % columns);

  int cellAt(int row, int column) =>
      calendar ? column * rows + row : row * columns + column;

  /// The most weeks that fit in [width] without getting too small to tell apart.
  static int weeksIn(double width, TextScaler scaler) =>
      math.max(1, (width - scaler.scale(34)) ~/ 10.5);
}

/// Everything written around a grid, laid out once.
///
/// It also knows where the cells go, because they get the room that is left.
class CellText {
  CellText({
    required this.shape,
    required this.ink,
    required TextScaler scaler,
    required List<String> rowNames,
    required List<(int column, String name)> columnNames,
    required String caption,
    required (String low, String high)? keyWords,
  }) {
    TextPainter lay(String text, TextStyle style) => TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();

    final small = ink.axisStyle;
    final quiet = KType.caption.tint(ink.text);
    rows = [for (final name in rowNames) lay(name, small)];
    columns = [for (final (at, name) in columnNames) (at, lay(name, small))];
    if (caption.isNotEmpty) this.caption = lay(caption, quiet);
    if (keyWords case (final low, final high)?) {
      key = (lay(low, quiet), lay(high, quiet));
    }

    _gutter = rows.fold(0.0, (w, t) => math.max(w, t.width)) + 9;
    final measure = lay('0', small);
    _line = measure.height;
    measure.dispose();
    // The bubble has to fit above the first row. So do the caption and the
    // names of a calendar.
    final head = this.caption == null ? 0.0 : this.caption!.height + 7;
    final names = shape.calendar ? _line + _air : 0.0;
    _reach = ChartBubble.heightOf(scaler) + CellPlan.lift;
    _lane = math.max(_reach, head + names);
  }

  final CellShape shape;
  final ChartInk ink;
  late final List<TextPainter> rows;
  late final List<(int column, TextPainter text)> columns;
  TextPainter? caption;
  (TextPainter low, TextPainter high)? key;

  /// Left of the grid, for the names of the rows.
  late final double _gutter;

  /// Height of a line of names.
  late final double _line;

  /// Room above the grid.
  late final double _lane;

  /// From the top of a cell to the top of the value bubble above it.
  late final double _reach;

  /// Between the grid and the names of the columns.
  static const _air = 6.0;
  static const _largest = 28.0;

  CellPlan plan(double width) {
    final room = math.max(0.0, width - _gutter);
    final gap = room / shape.columns < 14 ? 2.0 : 3.0;
    final across = (room + gap) / shape.columns;
    final square = math.min(across, _largest);
    return CellPlan(
      left: _gutter,
      top: _lane,
      across: shape.calendar ? square : across,
      down: shape.calendar
          ? square
          : math.max(_line + 5, (across * .8).clamp(20, 30)),
      gap: gap,
      rows: shape.rows,
      columns: shape.columns,
    );
  }

  double heightFor(double width) =>
      plan(width).bottom + (shape.calendar ? 0 : _air + _line);

  /// Top of the names of the columns.
  double namesAt(CellPlan plan) =>
      shape.calendar ? plan.top - _air - _line : plan.bottom + _air;

  /// How much of a line of text that ends at [bottom] is under the value bubble
  /// when it is on [row]: 0 when it is clear, 1 when it can't be read.
  double coverOf(double bottom, CellPlan plan, double row) =>
      ((bottom - plan.cell(row, 0).top + _reach) / 6).clamp(0.0, 1.0);

  void dispose() {
    caption?.dispose();
    key?.$1.dispose();
    key?.$2.dispose();
    for (final t in rows) {
      t.dispose();
    }
    for (final (_, t) in columns) {
      t.dispose();
    }
  }
}

/// Where the cells of a grid are, at one width.
class CellPlan {
  const CellPlan({
    required this.left,
    required this.top,
    required this.across,
    required this.down,
    required this.gap,
    required this.rows,
    required this.columns,
  });

  /// How far the value bubble floats above its cell.
  static const lift = 9.0;

  final double left;
  final double top;

  /// From one cell to the next, [gap] included.
  final double across;
  final double down;
  final double gap;
  final int rows;
  final int columns;

  double get bottom => top + down * rows - gap;
  double get radius => math.min(4, (across - gap) * .28);

  /// The cell at [row] and [column], which may be fractions between cells.
  Rect cell(double row, double column) => Rect.fromLTWH(
    left + across * column,
    top + down * row,
    across - gap,
    down - gap,
  );

  /// The cell under [at], or the closest one when it is just outside the grid.
  (int row, int column)? nearest(Offset at) {
    if (at.dy < top - down || at.dy > bottom + down) return null;
    return (
      ((at.dy - top) / down).floor().clamp(0, rows - 1),
      ((at.dx - left) / across).floor().clamp(0, columns - 1),
    );
  }
}
