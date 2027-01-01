import 'package:flutter/widgets.dart';

/// Paints [draw] at [alpha]. Everything it paints has to be inside [bounds].
void paintFaded(Canvas canvas, Rect bounds, double alpha, VoidCallback draw) {
  if (alpha <= 0) return;
  if (alpha >= 1) return draw();
  canvas.saveLayer(bounds, Paint()..color = Color.fromRGBO(0, 0, 0, alpha));
  draw();
  canvas.restore();
}
