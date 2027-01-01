import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/rolling_number.dart';
import '../motion/springs.dart';
import '../theme/tokens.dart';
import 'chart_data.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_legend.dart';
import 'chart_scale.dart';
import 'chart_words.dart';
import 'column_chart.dart';
import 'legend_layout.dart';

/// How a whole splits into parts, over time.
///
/// The legend doubles as the table: it gives each part's share of everything
/// shown, and the amounts of one bar while you read it.
class StackedBars extends StatefulWidget {
  const StackedBars({
    super.key,
    required this.values,
    required this.labels,
    required this.series,
    this.height = 180,
    this.format,
    this.onFloor = false,
    this.onSelect,
    this.nameOf,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Stacked bar chart',
  });

  /// One list per bar, with one value per series.
  final List<List<double>> values;

  /// Names along the bottom, one per bar. As many as fit are shown.
  final List<String> labels;

  /// Names of the series, in the order of the chart colours. There are five
  /// colours, so from six series on the last ones are added up as "Other".
  final List<String> series;

  /// Height of the chart itself. The legend goes below it.
  final double height;
  final ChartFormat? format;

  /// Colours for the dark floor.
  final bool onFloor;

  /// Called with the bar someone taps or drags to.
  final ValueChanged<int>? onSelect;

  /// A longer name for the value bubble. Defaults to the label.
  final String Function(int index)? nameOf;
  final String emptyText;

  /// What the chart is about, for screen readers.
  final String semanticLabel;

  @override
  State<StackedBars> createState() => _StackedBarsState();
}

class _StackedBarsState extends State<StackedBars>
    with SingleTickerProviderStateMixin {
  /// 0 while the legend gives shares, 1 while it gives the amounts of a bar.
  late final _amounts = AnimationController(vsync: this, duration: Motion.base);

  /// The bar the legend is about. Stays while its amounts fade.
  int _said = 0;

  String _name(int i) =>
      widget.nameOf?.call(i) ??
      (i < widget.labels.length ? widget.labels[i] : '');

  void _read(int? bar) {
    final to = bar == null ? 0.0 : 1.0;
    Motion.reduced(context) ? _amounts.value = to : _amounts.animateTo(to);
    if (bar != null) setState(() => _said = bar);
  }

  @override
  void dispose() {
    _amounts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = ChartInk.of(context, onFloor: widget.onFloor);
    final format = widget.format ?? chartNumber;
    final split = _Split(widget, most: ink.series.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (split.isEmpty)
          EmptyChart(
            height: widget.height,
            semanticLabel: widget.semanticLabel,
            text: widget.emptyText,
            onFloor: widget.onFloor,
          )
        else
          ColumnChart(
            columns: split.bars,
            colors: ink.series,
            labels: widget.labels,
            height: widget.height,
            format: format,
            nameOf: _name,
            describe: (i) => [
              named(format(split.totals[i]), _name(i)),
              for (final (s, part) in split.series.indexed)
                '$part ${format(split.bars[i][s])}',
            ].join('. '),
            summary: [
              summarise(split.totals, format: format, nameOf: _name),
              for (final (s, part) in split.series.indexed)
                '$part ${Fmt.percent(split.shares[s])}.',
            ].join(' '),
            onFloor: widget.onFloor,
            semanticLabel: widget.semanticLabel,
            onRead: _read,
            onSelect: widget.onSelect,
          ),
        const V(Gap.md),
        ExcludeSemantics(
          child: ChartLegend(
            onFloor: widget.onFloor,
            items: [
              for (final (s, part) in split.series.indexed)
                LegendItem(
                  part,
                  figure: split.total == 0
                      ? null
                      : _Figure(
                          share: split.shares[s],
                          amounts: [for (final bar in split.bars) bar[s]],
                          bar: math.min(_said, split.bars.length - 1),
                          swap: _amounts,
                          format: format,
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The numbers of a [StackedBars], with as many series as there are colours.
class _Split {
  _Split(StackedBars chart, {required int most})
    : series = foldNames(chart.series, most),
      bars = [
        for (final bar in chart.values)
          foldTail([
            for (var s = 0; s < chart.series.length; s++)
              s < bar.length && bar[s].isFinite ? math.max(0, bar[s]) : 0,
          ], most),
      ];

  final List<String> series;
  final List<List<double>> bars;

  bool get isEmpty => bars.isEmpty || series.isEmpty;

  static double _sum(Iterable<double> v) => v.fold(0, (a, b) => a + b);

  /// Height of every bar.
  late final List<double> totals = [for (final bar in bars) _sum(bar)];
  late final double total = _sum(totals);

  /// How much of everything belongs to each series.
  late final List<double> shares = [
    for (var s = 0; s < series.length; s++)
      total == 0 ? 0 : _sum(bars.map((bar) => bar[s])) / total,
  ];
}

/// A share that turns into an amount while a bar is being read.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.share,
    required this.amounts,
    required this.bar,
    required this.swap,
    required this.format,
  });

  final double share;

  /// The amount in every bar.
  final List<double> amounts;
  final int bar;

  /// 0 shows the share, 1 the amount.
  final Animation<double> swap;
  final ChartFormat format;

  @override
  Widget build(BuildContext context) {
    RollingNumber figure(String key, double value, ChartFormat format) =>
        RollingNumber(
          value,
          key: ValueKey(key),
          format: (v) => format(v.toDouble()),
          style: const TextStyle(),
          mass: Mass.kg5,
          rollIn: false,
        );
    final whole = figure('share', share, Fmt.percent);
    final part = figure('amount', amounts[bar], format);
    return LegendRoom(
      width: _roomFor([
        Fmt.percent(share),
        for (final v in amounts) format(v),
      ], MediaQuery.textScalerOf(context)),
      // One goes before the other comes. They never overlap, and neither has to
      // make room for the other.
      child: AnimatedBuilder(
        animation: swap,
        builder: (context, _) => Opacity(
          opacity: (swap.value * 2 - 1).abs(),
          child: swap.value < .5 ? whole : part,
        ),
      ),
    );
  }

  /// The width of the longest of a few figures.
  static double _roomFor(List<String> figures, TextScaler scaler) {
    final text = TextPainter(
      text: TextSpan(
        text: figures.reduce((a, b) => b.length > a.length ? b : a),
        style: LegendItem.figureStyle,
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final width = text.width;
    text.dispose();
    return width;
  }
}
