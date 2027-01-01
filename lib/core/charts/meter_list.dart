import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../format.dart';
import '../motion/springs.dart';
import '../theme/type.dart';
import 'chart_empty.dart';
import 'chart_ink.dart';
import 'chart_motion.dart';

/// Several amounts, each against its own limit: a name, a figure, and a bar
/// that fills.
///
/// Everything is written out, so there is nothing to tap.
class MeterList extends StatefulWidget {
  const MeterList({
    super.key,
    required this.rows,
    this.onFloor = false,
    this.emptyText = 'No data yet',
  });

  /// [text] is the figure as people read it, such as "9 of 12 in use".
  final List<(String label, double value, double limit, String text)> rows;

  /// Colours for the dark floor.
  final bool onFloor;
  final String emptyText;

  @override
  State<MeterList> createState() => _MeterListState();
}

class _MeterListState extends State<MeterList>
    with TickerProviderStateMixin, ChartEntrance {
  late final _fills = SpringSet(this);

  List<double> get _targets => [
    for (final (_, value, limit, _) in widget.rows)
      limit > 0 && value.isFinite ? math.max(0, value / limit) : 0,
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
  void didUpdateWidget(MeterList old) {
    super.didUpdateWidget(old);
    if (!entered || listEquals(old.rows, widget.rows)) return;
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
    if (widget.rows.isEmpty) {
      return EmptyChart(
        height: 72,
        semanticLabel: 'Meters',
        text: widget.emptyText,
        onFloor: widget.onFloor,
      );
    }
    final ink = ChartInk.of(context, onFloor: widget.onFloor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 14,
      children: [
        for (final (i, (label, value, limit, text)) in widget.rows.indexed)
          Semantics(
            label: label,
            value: limit > 0 ? '$text, ${Fmt.percent(value / limit)}' : text,
            excludeSemantics: true,
            child: Column(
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
                    Text(
                      text,
                      style: KType.caption.tabular.tint(ink.text),
                      maxLines: 1,
                    ),
                  ],
                ),
                RepaintBoundary(
                  child: CustomPaint(
                    size: const Size(double.infinity, 8),
                    painter: _MeterPainter(_fills, i, ink),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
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
