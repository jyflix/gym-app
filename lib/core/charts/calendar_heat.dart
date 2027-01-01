import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import 'cell_grid.dart';
import 'cell_layout.dart';
import 'chart_scale.dart';

/// A training calendar: a column per week, a square per day, darker for more.
///
/// Fits the width. A narrow screen shows fewer weeks instead of tiny squares.
/// Today has an outline. Uses a [LayoutBuilder], so don't put it inside an
/// `IntrinsicHeight`.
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
            ? math.min(weeks, CellShape.weeksIn(box.maxWidth, scaler))
            : weeks,
      ),
    );
  }

  Widget _grid(int weeks) {
    final format = this.format ?? chartNumber;
    final calendar = _Calendar(days, end: end, weeks: math.max(1, weeks));
    final values = calendar.values;
    String amount(double v) => v <= 0 ? restText : format(v);
    String date(int i) => Fmt.date(calendar.dateOf(i));
    String say(int i) => '${date(i)}, ${amount(values[i])}';

    final tally =
        '${Fmt.count(calendar.active, 'active day')} in '
        '${Fmt.count(calendar.weeks, 'week')}';
    return CellGrid(
      shape: CellShape.calendar(weeks: calendar.weeks),
      values: values,
      rowNames: [
        for (var d = 0; d < 7; d++)
          const {0, 2, 4}.contains(d)
              ? Fmt.shortWeekday(calendar.dateOf(d))
              : '',
      ],
      columnNames: [
        for (final week in calendar.monthStarts)
          (week, Fmt.shortMonth(calendar.dateOf(week * 7))),
      ],
      wave: (row, column) => column + row / 7,
      format: amount,
      nameOf: date,
      describe: say,
      summary: calendar.active == 0
          ? '$tally.'
          : '$tally. Last ${say(calendar.latest)}. '
                'Highest ${say(calendar.best)}.',
      caption: caption ?? tally,
      onFloor: onFloor,
      semanticLabel: semanticLabel,
      ringed: calendar.today,
    );
  }
}

/// Amounts for every day from a Monday up to the last day, without gaps.
class _Calendar {
  _Calendar(
    Map<DateTime, double> amounts, {
    required DateTime end,
    required this.weeks,
  }) : _first = DateTime(
         end.year,
         end.month,
         end.day - (end.weekday - 1) - (weeks - 1) * 7,
       ) {
    final sums = <DateTime, double>{};
    for (final MapEntry(:key, :value) in amounts.entries) {
      if (!value.isFinite) continue;
      sums.update(dayOf(key), (sum) => sum + value, ifAbsent: () => value);
    }
    values = [
      for (var i = 0; i <= daysBetween(_first, end); i++) sums[dateOf(i)] ?? 0,
    ];
  }

  final int weeks;
  final DateTime _first;
  late final List<double> values;

  DateTime dateOf(int day) =>
      DateTime(_first.year, _first.month, _first.day + day);

  int get active => values.where((v) => v > 0).length;
  int get latest => values.lastIndexWhere((v) => v > 0);

  int get best {
    var best = 0;
    for (final (i, v) in values.indexed) {
      if (v > values[best]) best = i;
    }
    return best;
  }

  int? get today => switch (daysBetween(_first, now())) {
    final day when day >= 0 && day < values.length => day,
    _ => null,
  };

  /// The first week, and every week that starts in a new month.
  Iterable<int> get monthStarts => Iterable<int>.generate(weeks)
      .where((w) => w == 0 || dateOf(w * 7).month != dateOf(w * 7 - 7).month);
}
