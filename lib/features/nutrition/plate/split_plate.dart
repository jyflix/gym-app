import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../domain/nutrition.dart';
import 'macro.dart';
import 'porcelain.dart';
import 'spring_rack.dart';

/// Where protein, carbs and fat end on a rim, in turns from the top.
List<double> splitEnds(Macros m) {
  final [protein, carbs, fat] = energySplit(m);
  return [protein, protein + carbs, protein + carbs + fat];
}

/// What something is made of, as a small plate for lists: the whole rim, split
/// into protein, carbs and fat by the energy they bring.
class SplitPlate extends StatelessWidget {
  const SplitPlate({
    super.key,
    required this.macros,
    required this.size,
    this.child,
  });

  final Macros macros;
  final double size;

  /// Stands in the well.
  final Widget? child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: SplitPainter(ends: splitEnds(macros), k: context.k),
    child: SizedBox.square(
      dimension: size,
      child: child == null ? null : Center(child: child),
    ),
  );
}

/// A large [SplitPlate] with words on its rim. The glaze runs around it when it
/// is served, and moves over when the food changes.
class ServedPlate extends StatefulWidget {
  const ServedPlate({
    super.key,
    required this.macros,
    required this.size,
    required this.words,
    this.child,
  });

  final Macros macros;
  final double size;

  /// One line for each part: protein, carbs, fat.
  final List<String> words;
  final Widget? child;

  @override
  State<ServedPlate> createState() => _ServedPlateState();
}

class _ServedPlateState extends State<ServedPlate>
    with TickerProviderStateMixin {
  late final _ends = SpringRack(this, const [0, 0, 0]);
  final _type = RimType();
  bool _served = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_served) return;
    _served = true;
    _ends.aim(splitEnds(widget.macros), still: Motion.reduced(context));
  }

  @override
  void didUpdateWidget(ServedPlate old) {
    super.didUpdateWidget(old);
    if (old.macros == widget.macros) return;
    _ends.aim(splitEnds(widget.macros), still: Motion.reduced(context));
  }

  @override
  void dispose() {
    _ends.dispose();
    _type.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(
      animation: _ends.moves,
      builder: (context, child) => CustomPaint(
        size: Size.square(widget.size),
        painter: SplitPainter(
          ends: _ends.values,
          k: context.k,
          type: _type,
          words: widget.words,
        ),
        child: child,
      ),
      child: SizedBox.square(
        dimension: widget.size,
        child: widget.child == null ? null : Center(child: widget.child),
      ),
    ),
  );
}

/// Paints porcelain with its rim split at [ends].
class SplitPainter extends CustomPainter {
  SplitPainter({
    required this.ends,
    required this.k,
    this.start = 0,
    this.type,
    this.words = const [],
    this.margin = 10,
  });

  /// Where protein starts, in turns from the top.
  final double start;

  /// Where protein, carbs and fat end, in turns from the top.
  final List<double> ends;
  final KPalette k;

  /// Needed for [words].
  final RimType? type;
  final List<String> words;

  /// Room on a part that its words leave free.
  final double margin;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    if (r <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    // Small plates have a broader rim, or the colours would be hard to see.
    final small = r < 44;
    paintPorcelain(canvas, r, well: small ? .6 : PlateShape.well);

    final band = r * (small ? .25 : PlateShape.band);
    final mid = r * (small ? .8 : PlateShape.rim);
    final gap = (small ? 1.6 : 3) / mid;
    final ring = Rect.fromCircle(center: Offset.zero, radius: mid);
    final glaze = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band;
    if (ends.last - start < .995) {
      canvas.drawOval(ring, glaze..color = bareRim);
    }
    var from = start;
    for (final (i, macro) in Macro.values.indexed) {
      final to = ends[i];
      final sweep = (to - from) * 2 * math.pi - gap;
      final at = (from - .25) * 2 * math.pi + gap / 2;
      from = to;
      if (sweep <= 0) continue;
      canvas.drawArc(ring, at, sweep, false, glaze..color = macro.glaze(k));
      final type = this.type;
      if (type == null || i >= words.length) continue;
      paintRimWords(
        canvas,
        type,
        // "21 g protein", or just "21 g".
        [words[i], words[i].split(' ').take(2).join(' ')],
        color: macro.onGlaze(k),
        r: r,
        mid: mid,
        at: at + sweep / 2,
        sweep: sweep,
        margin: margin,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SplitPainter old) =>
      old.start != start ||
      old.k != k ||
      !listEquals(old.ends, ends) ||
      !listEquals(old.words, words);
}

/// Writes the first of [options] that fits on a part of the rim. Nothing when
/// the part is too short for all of them.
void paintRimWords(
  Canvas canvas,
  RimType type,
  List<String> options, {
  required Color color,
  required double r,
  required double mid,
  required double at,
  required double sweep,
  double margin = 10,
}) {
  final style = KType.make(
    math.max(11.5, r * .1),
    weight: 700,
    width: 108,
    height: 1,
  ).tint(color);
  for (final text in options) {
    if (type.widthOf(text, style) > sweep * mid - margin) continue;
    type.paint(canvas, text, style, radius: mid, angle: at);
    return;
  }
}
