import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/pressable.dart';
import '../motion/springs.dart';
import '../theme/type.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';
import 'rolling_text.dart';

/// Several amounts, each against its own limit: a name, a figure, and a bar
/// that fills.
///
/// Every number is written out. Give it [onTap] to open more about a row.
class MeterList extends StatelessWidget {
  const MeterList({
    super.key,
    required this.rows,
    this.onTap,
    this.onFloor = false,
    this.emptyText = 'No data yet',
    this.semanticLabel = 'Meters',
  });

  /// [text] is the figure as people read it, such as "9 of 12 in use".
  final List<(String label, double value, double limit, String text)> rows;
  final ValueChanged<int>? onTap;

  /// Colours for the dark floor.
  final bool onFloor;
  final String emptyText;

  /// What the list is about, for screen readers.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) => rows.isEmpty
      ? EmptyChart(
          height: 72,
          semanticLabel: semanticLabel,
          text: emptyText,
          onFloor: onFloor,
        )
      : _Meters(this);
}

/// A [MeterList] with at least one row.
class _Meters extends StatefulWidget {
  const _Meters(this.chart);

  final MeterList chart;

  @override
  State<_Meters> createState() => _MetersState();
}

class _MetersState extends State<_Meters>
    with TickerProviderStateMixin, ChartEntrance {
  /// How full every bar is. More than 1 is over the limit.
  late final _fills = SpringSet(this);

  static double _share(double value, double limit) =>
      limit > 0 && value.isFinite ? math.max(0, value / limit) : 0;

  List<double> get _targets => [
    for (final (_, value, limit, _) in widget.chart.rows) _share(value, limit),
  ];

  @override
  void enter({required bool still}) {
    final targets = _targets;
    if (still) return _fills.place(targets);
    _fills
      ..place(List.filled(targets.length, 0))
      ..aim(targets, delay: (i) => .1 + .06 * math.min(i, 8));
  }

  @override
  void didUpdateWidget(_Meters old) {
    super.didUpdateWidget(old);
    if (!entered || listEquals(old.chart.rows, widget.chart.rows)) return;
    final targets = _targets;
    if (_fills.length != targets.length) {
      _fills.place([
        for (var i = 0; i < targets.length; i++)
          i < _fills.length ? _fills[i] : 0,
      ]);
    }
    Motion.reduced(context) ? _fills.place(targets) : _fills.aim(targets);
  }

  @override
  void dispose() {
    _fills.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = ChartInk.of(context, onFloor: widget.chart.onFloor);
    final onTap = widget.chart.onTap;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.chart.semanticLabel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: onTap == null ? _gap : 0,
        children: [
          for (final (i, (label, value, limit, text))
              in widget.chart.rows.indexed)
            _row(
              label: label,
              value: limit > 0
                  ? '$text, ${Fmt.percent(_share(value, limit))}'
                  : text,
              onTap: onTap == null ? null : () => onTap(i),
              child: _Meter(
                label: label,
                text: text,
                ink: ink,
                bar: _MeterPainter(_fills, i, ink),
              ),
            ),
        ],
      ),
    );
  }

  static const _gap = 14.0;

  /// A row for the eyes, for screen readers, and for a thumb.
  Widget _row({
    required String label,
    required String value,
    required VoidCallback? onTap,
    required Widget child,
  }) => onTap == null
      ? Semantics(
          label: label,
          value: value,
          excludeSemantics: true,
          child: child,
        )
      : Pressable(
          onTap: onTap,
          label: '$label, $value',
          scale: .985,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: _gap / 2),
            child: child,
          ),
        );
}

class _Meter extends StatelessWidget {
  const _Meter({
    required this.label,
    required this.text,
    required this.ink,
    required this.bar,
  });

  final String label;
  final String text;
  final ChartInk ink;
  final CustomPainter bar;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              label,
              style: KType.strong.size(14.5).tint(ink.strong),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          RollingText(text, style: KType.caption.tint(ink.text)),
        ],
      ),
      RepaintBoundary(
        child: CustomPaint(size: const Size(double.infinity, 8), painter: bar),
      ),
    ],
  );
}

class _MeterPainter extends CustomPainter {
  _MeterPainter(this.fills, this.row, this.ink) : super(repaint: fills);

  final SpringSet fills;
  final int row;
  final ChartInk ink;

  @override
  void paint(Canvas canvas, Size size) {
    final round = Radius.circular(size.height / 2);
    final track = RRect.fromRectAndRadius(Offset.zero & size, round);
    canvas.drawRRect(track, Paint()..color = ink.well);
    final fill = row < fills.length ? fills[row] : 0.0;
    if (fill <= .001) return;
    // Past the limit the bar is full, and a notch marks where the limit was.
    final share = math.min(1.0, fill);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          0,
          0,
          math.max(size.height, size.width * share),
          size.height,
        ),
        round,
      ),
      Paint()..color = ink.mark,
    );
    if (fill > 1.005) {
      final x = size.width / fill;
      canvas.drawRect(
        Rect.fromLTWH(x - 1, 0, 2, size.height),
        Paint()..color = ink.ground,
      );
    }
  }

  @override
  bool shouldRepaint(_MeterPainter old) => true;
}
