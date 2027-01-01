import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'chart_ink.dart';
import 'legend_layout.dart';

/// The shape of a legend key. It matches the mark it stands for.
enum LegendMark { block, line, outline }

/// One name in a [ChartLegend].
@immutable
class LegendItem {
  const LegendItem(
    this.label, {
    this.color,
    this.figure,
    this.mark = LegendMark.block,
  });

  final String label;

  /// Defaults to the series colour for its place in the legend.
  final Color? color;

  /// A number after the name, usually a [Text].
  final Widget? figure;

  static final figureStyle = KType.caption.weight(680).tabular;
  final LegendMark mark;
}

/// Names for the colours in a chart, in one row or in columns that line up.
///
/// Text stays in text colours: the key beside it says which series it is.
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items, this.onFloor = false});

  final List<LegendItem> items;
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final ink = ChartInk.of(context, onFloor: onFloor);
    return LegendLayout(
      children: [
        for (final (i, item) in items.indexed)
          _Entry(
            item: item,
            color: item.color ?? ink.series[i % ink.series.length],
            ink: ink,
          ),
      ],
    );
  }
}

class _Entry extends StatelessWidget {
  const _Entry({required this.item, required this.color, required this.ink});

  final LegendItem item;
  final Color color;
  final ChartInk ink;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    // Pushes the figure to the end when the legend is one column.
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Flexible(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomPaint(
              size: const Size(12, 12),
              painter: _KeyPainter(color, item.mark),
            ),
            const H(6),
            Flexible(
              child: Text(
                item.label,
                style: KType.caption.tint(ink.text),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      if (item.figure case final figure?)
        Padding(
          padding: const EdgeInsets.only(left: 6),
          child: DefaultTextStyle.merge(
            style: LegendItem.figureStyle.tint(ink.strong),
            maxLines: 1,
            child: figure,
          ),
        ),
    ],
  );
}

class _KeyPainter extends CustomPainter {
  const _KeyPainter(this.color, this.mark);

  final Color color;
  final LegendMark mark;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(1);
    final paint = Paint()..color = color;
    switch (mark) {
      case LegendMark.block:
        canvas.drawRRect(
          RRect.fromRectAndRadius(box, const Radius.circular(3)),
          paint,
        );
      case LegendMark.line:
        canvas.drawLine(
          Offset(0, size.height / 2),
          Offset(size.width, size.height / 2),
          paint
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round,
        );
      case LegendMark.outline:
        canvas.drawRRect(
          RRect.fromRectAndRadius(box.deflate(.75), const Radius.circular(2.5)),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
  }

  @override
  bool shouldRepaint(_KeyPainter old) => old.color != color || old.mark != mark;
}
