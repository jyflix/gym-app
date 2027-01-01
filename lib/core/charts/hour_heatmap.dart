import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import 'cell_grid.dart';
import 'cell_layout.dart';
import 'chart_empty.dart';
import 'chart_scale.dart';

/// The busy hours of a week: a row per day, a column per hour.
///
/// Tap a cell, or hold and move, to read it.
class HourHeatmap extends StatelessWidget {
  const HourHeatmap({
    super.key,
    required this.values,
    required this.firstHour,
    this.format,
    this.keyWords = ('Quiet', 'Busy'),
    this.onFloor = false,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Busy hours of the week',
  });

  /// Seven rows, Monday to Sunday, with one value per hour.
  final List<List<double>> values;

  /// Hour of the first column, from 0 to 23.
  final int firstHour;

  /// Defaults to people: "48 people".
  final ChartFormat? format;

  /// What the lightest and the darkest colour mean.
  final (String low, String high) keyWords;

  /// Colours for the dark floor.
  final bool onFloor;
  final String emptyText;

  /// What the chart is about, for screen readers.
  final String semanticLabel;

  static String _people(double v) => Fmt.count(v.round(), 'person', 'people');

  @override
  Widget build(BuildContext context) {
    final hours = values.fold(0, (n, row) => math.max(n, row.length));
    if (hours == 0) {
      return EmptyChart(
        height: 160,
        semanticLabel: semanticLabel,
        text: emptyText,
        onFloor: onFloor,
      );
    }
    final format = this.format ?? _people;
    final cells = [
      for (final row in values)
        for (var h = 0; h < hours; h++)
          h < row.length && row[h].isFinite ? row[h] : 0.0,
    ];
    // Any Monday will do.
    DateTime slot(int cell) =>
        DateTime(2024, 1, 1 + cell ~/ hours, firstHour + cell % hours);
    String name(int cell) =>
        '${Fmt.weekday(DateTime(2024, 1, 1 + cell ~/ hours))} '
        '${Fmt.time(slot(cell))}';
    var busiest = 0;
    var quietest = 0;
    for (final (i, v) in cells.indexed) {
      if (v > cells[busiest]) busiest = i;
      if (v < cells[quietest]) quietest = i;
    }
    return CellGrid(
      shape: CellShape.table(rows: values.length, columns: hours),
      values: cells,
      rowNames: [
        for (var d = 0; d < values.length; d++)
          Fmt.shortWeekday(DateTime(2024, 1, 1 + d)),
      ],
      columnNames: [for (var h = 0; h < hours; h += 3) (h, Fmt.time(slot(h)))],
      wave: (row, column) => (row + column).toDouble(),
      format: format,
      nameOf: name,
      describe: (i) => '${name(i)}, ${format(cells[i])}',
      summary:
          'Highest ${name(busiest)}, ${format(cells[busiest])}. '
          'Lowest ${name(quietest)}, ${format(cells[quietest])}.',
      onFloor: onFloor,
      semanticLabel: semanticLabel,
      keyWords: keyWords,
    );
  }
}
