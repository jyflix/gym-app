import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/rolling_number.dart';
import '../motion/springs.dart';
import '../theme/tokens.dart';
import 'chart_axes.dart';
import 'chart_ink.dart';
import 'chart_legend.dart';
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

class _StackedBarsState extends State<StackedBars> {
  int? _reading;

  /// Width of the longest of a few figures.
  double _widest(List<String> figures) {
    final text = TextPainter(
      text: TextSpan(
        text: figures.reduce((a, b) => b.length > a.length ? b : a),
        style: LegendItem.figureStyle,
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = text.width;
    text.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final ink = ChartInk.of(context, onFloor: widget.onFloor);
    final format = widget.format ?? chartNumber;
    final most = ink.series.length;
    final series = foldNames(widget.series, most);
    final bars = [
      for (final bar in widget.values)
        foldTail([
          for (var s = 0; s < widget.series.length; s++)
            s < bar.length && bar[s].isFinite ? math.max(0.0, bar[s]) : 0.0,
        ], most),
    ];
    double sum(Iterable<double> v) => v.fold(0, (a, b) => a + b);
    final totals = [for (final bar in bars) sum(bar)];
    final all = sum(totals);
    final shares = [
      for (var s = 0; s < series.length; s++)
        all == 0 ? 0.0 : sum([for (final bar in bars) bar[s]]) / all,
    ];
    String name(int i) =>
        widget.nameOf?.call(i) ??
        (i < widget.labels.length ? widget.labels[i] : '');

    final reading = _reading != null && _reading! < bars.length
        ? _reading
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ColumnChart(
          columns: series.isEmpty ? const [] : bars,
          labels: widget.labels,
          height: widget.height,
          format: format,
          nameOf: name,
          describe: (i) => [
            named(format(totals[i]), name(i)),
            for (final (s, part) in series.indexed)
              '$part ${format(bars[i][s])}',
          ].join('. '),
          summary: [
            summarise(totals, format: format, nameOf: name),
            for (final (s, part) in series.indexed)
              '$part ${Fmt.percent(shares[s])}.',
          ].join(' '),
          onFloor: widget.onFloor,
          emptyText: widget.emptyText,
          semanticLabel: widget.semanticLabel,
          colors: ink.series,
          onRead: (i) => setState(() => _reading = i),
          onSelect: widget.onSelect,
        ),
        const V(Gap.md),
        ExcludeSemantics(
          child: ChartLegend(
            onFloor: widget.onFloor,
            items: [
              for (final (s, part) in series.indexed)
                LegendItem(
                  part,
                  figure: all == 0
                      ? null
                      : _Figure(
                          share: Fmt.percent(shares[s]),
                          amount: reading == null ? null : bars[reading][s],
                          format: format,
                          room: _widest([
                            Fmt.percent(shares[s]),
                            for (final bar in bars) format(bar[s]),
                          ]),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A share that turns into an amount while a bar is being read.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.share,
    required this.amount,
    required this.format,
    required this.room,
  });

  final String share;
  final double? amount;
  final ChartFormat format;
  final double room;

  @override
  Widget build(BuildContext context) => LegendRoom(
    width: room,
    child: AnimatedSwitcher(
      duration: Motion.reduced(context) ? Duration.zero : Motion.fast,
      layoutBuilder: (child, old) => Stack(
        alignment: Alignment.centerRight,
        children: [
          // Fades out without holding on to its width.
          for (final o in old) Positioned(right: 0, child: o),
          ?child,
        ],
      ),
      child: amount == null
          ? Text(share, key: const ValueKey('share'))
          : RollingNumber(
              amount!,
              key: const ValueKey('amount'),
              format: (v) => format(v.toDouble()),
              style: DefaultTextStyle.of(context).style,
              mass: Mass.kg5,
              rollIn: false,
            ),
    ),
  );
}
