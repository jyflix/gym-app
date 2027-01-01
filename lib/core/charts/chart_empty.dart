import 'package:flutter/widgets.dart';

import '../theme/type.dart';
import 'chart_ink.dart';

/// What a chart shows before it has data: a flat baseline and a few words.
class EmptyChart extends StatelessWidget {
  const EmptyChart({
    super.key,
    required this.height,
    required this.semanticLabel,
    this.text = 'No data yet',
    this.onFloor = false,
  });

  final double height;
  final String semanticLabel;
  final String text;
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final ink = ChartInk.of(context, onFloor: onFloor);
    return Semantics(
      label: semanticLabel,
      value: text,
      excludeSemantics: true,
      child: CustomPaint(
        painter: _BaselinePainter(ink.axis),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(
            child: Text(
              text,
              style: KType.caption.tint(ink.text),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

class _BaselinePainter extends CustomPainter {
  const _BaselinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawLine(
    Offset(0, size.height - .5),
    Offset(size.width, size.height - .5),
    Paint()
      ..color = color
      ..strokeWidth = 1,
  );

  @override
  bool shouldRepaint(_BaselinePainter old) => old.color != color;
}
