import 'package:flutter/widgets.dart';

import 'chart_data.dart';
import 'chart_empty.dart';
import 'chart_scale.dart';
import 'chart_words.dart';
import 'column_chart.dart';

/// Amounts side by side.
///
/// Bars rise one after another. Tap one, or drag over them, to read a value.
/// With a [highlight] that bar carries the colour and its number, and the rest
/// step back.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    this.highlight,
    this.height = 160,
    this.format,
    this.onFloor = false,
    this.onSelect,
    this.goal,
    this.goalLabel,
    this.nameOf,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Bar chart',
  });

  final List<double> values;

  /// Names along the bottom, one per bar. As many as fit are shown.
  final List<String> labels;
  final int? highlight;

  /// Everything included: value bubble, plot and names.
  final double height;
  final ChartFormat? format;

  /// Colours for the dark floor.
  final bool onFloor;

  /// Called with the bar someone taps or drags to.
  final ValueChanged<int>? onSelect;

  /// Draws a dashed line at this value.
  final double? goal;

  /// Written before the goal's number. Defaults to "Goal".
  final String? goalLabel;

  /// A longer name for the value bubble, such as "Thu 12 Mar". Defaults to the
  /// label.
  final String Function(int index)? nameOf;
  final String emptyText;

  /// What the chart is about, for screen readers.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    if (this.values.isEmpty) {
      return EmptyChart(
        height: height,
        semanticLabel: semanticLabel,
        text: emptyText,
        onFloor: onFloor,
      );
    }
    final format = this.format ?? chartNumber;
    final values = drawable(this.values);
    final goal = drawableOrNull(this.goal);
    String name(int i) =>
        nameOf?.call(i) ?? (i < labels.length ? labels[i] : '');
    return ColumnChart(
      columns: [
        for (final v in values) [v],
      ],
      labels: labels,
      height: height,
      format: format,
      nameOf: name,
      describe: (i) => named(format(values[i]), name(i)),
      summary: [
        summarise(values, format: format, nameOf: name),
        if (goal != null) '${goalText(goalLabel, format(goal))}.',
      ].join(' '),
      onFloor: onFloor,
      semanticLabel: semanticLabel,
      highlight: highlight,
      goal: goal,
      goalLabel: goalLabel,
      onSelect: onSelect,
    );
  }
}
