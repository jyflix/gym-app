import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import 'cell_grid.dart';
import 'chart_axes.dart';

/// A training calendar: a column per week, a square per day, darker for more.
///
/// Fits the width. A narrow screen shows fewer weeks instead of tiny squares.
/// Today has an outline.
class CalendarHeat extends StatelessWidget {
  const CalendarHeat({
    super.key,
    required this.days,
    required this.end,
    this.weeks = 16,
    this.format,
    this.restText = 'Rest day',
    this.caption,
    this.onFloor = false,
    this.semanticLabel = 'Training calendar',
  });

  /// Amount per day. The time of day is ignored, and days on the same date are
  /// added up.
  final Map<DateTime, double> days;

  /// The last day shown.
  final DateTime end;

  /// Columns, counting back from the week of [end].
  final int weeks;
  final ChartFormat? format;

  /// What a day without an amount is called.
  final String restText;

  /// The line above the calendar. Defaults to "34 active days in 16 weeks".
  /// Pass an empty string to leave it out.
  final String? caption;

  /// Colours for the dark floor.
  final bool onFloor;

  /// What the calendar is about, for screen readers.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, box) => _grid(
        box.hasBoundedWidth
            ? math.min(weeks, CellGrid.columnsIn(box.maxWidth, scaler))
            : weeks,
      ),
    );
  }

  Widget _grid(int weeks) {
    final format = this.format ?? chartNumber;
    final columns = math.max(1, weeks);
    final last = dayOf(end);
    final monday = DateTime(
      last.year,
      last.month,
      last.day - (last.weekday - 1) - (columns - 1) * 7,
    );
    DateTime dateOf(int cell) =>
        DateTime(monday.year, monday.month, monday.day + cell);

    final sums = <DateTime, double>{};
    for (final MapEntry(:key, :value) in days.entries) {
      if (value.isFinite) {
        sums.update(dayOf(key), (v) => v + value, ifAbsent: () => value);
      }
    }
    final values = [
      for (var i = 0; i <= daysBetween(monday, last); i++)
        sums[dateOf(i)] ?? 0.0,
    ];

    var best = 0;
    var active = 0;
    var latest = -1;
    for (final (i, v) in values.indexed) {
      if (v > values[best]) best = i;
      if (v > 0) {
        active++;
        latest = i;
      }
    }
    final today = daysBetween(monday, now());
    String say(int i) =>
        '${Fmt.date(dateOf(i))}, '
        '${values[i] <= 0 ? restText : format(values[i])}';

    final tally =
        '${Fmt.count(active, 'active day')} in ${Fmt.count(columns, 'week')}';
    return CellGrid(
      rows: 7,
      columns: columns,
      values: values,
      byColumn: true,
      rowNames: [
        for (var d = 0; d < 7; d++)
          d.isEven && d < 6 ? Fmt.shortWeekday(DateTime(2024, 1, 1 + d)) : '',
      ],
      columnNames: [
        for (var w = 0; w < columns; w++)
          if (w == 0 || dateOf(w * 7).month != dateOf(w * 7 - 7).month)
            (w, Fmt.shortMonth(dateOf(w * 7))),
      ],
      square: true,
      wave: (row, column) => column + row / 7,
      format: (v) => v <= 0 ? restText : format(v),
      nameOf: (i) => Fmt.date(dateOf(i)),
      describe: say,
      summary: latest < 0
          ? '$tally.'
          : '$tally. Last ${say(latest)}. Highest ${say(best)}.',
      caption: caption ?? tally,
      onFloor: onFloor,
      semanticLabel: semanticLabel,
      ringed: today >= 0 && today < values.length ? today : null,
    );
  }
}
