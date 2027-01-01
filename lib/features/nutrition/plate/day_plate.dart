import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../domain/nutrition.dart';
import 'macro.dart';
import 'porcelain.dart';
import 'spring_rack.dart';

/// One day on a plate: an arc for each macro, as long as the target was met.
///
/// Give it another day and the arcs move over with weight, the grams on them
/// counting along. Too much piles up over the edge of the plate.
class DayPlate extends StatefulWidget {
  const DayPlate({
    super.key,
    required this.eaten,
    required this.target,
    required this.size,
    this.turn = 0,
    this.delay = Duration.zero,
    this.child,
  });

  /// Null when nothing was logged.
  final Macros? eaten;
  final Macros target;
  final double size;

  /// Rotation in turns. The middle stays upright.
  final double turn;
  final Duration delay;

  /// Stands in the well.
  final Widget? child;

  @override
  State<DayPlate> createState() => _DayPlateState();
}

class _DayPlateState extends State<DayPlate> with TickerProviderStateMixin {
  late final _fills = SpringRack(this, const [0, 0, 0]);
  final _type = RimType();
  Timer? _wait;
  bool _served = false;

  List<double> get _shares => [
    for (final m in Macro.values)
      switch (widget.eaten) {
        null => 0,
        _ when m.of(widget.target) <= 0 => 0,
        final eaten => m.of(eaten) / m.of(widget.target),
      },
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_served || _wait != null) return;
    if (Motion.reduced(context)) return _serve();
    _wait = Timer(widget.delay, _serve);
  }

  void _serve() {
    if (!mounted) return;
    _served = true;
    _fills.aim(_shares, still: Motion.reduced(context));
  }

  @override
  void didUpdateWidget(DayPlate old) {
    super.didUpdateWidget(old);
    if (!_served) return;
    if (old.eaten == widget.eaten && old.target == widget.target) return;
    _fills.aim(_shares, still: Motion.reduced(context));
  }

  @override
  void dispose() {
    _wait?.cancel();
    _fills.dispose();
    _type.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _DayPainter(
        fills: _fills,
        type: _type,
        target: widget.target,
        empty: widget.eaten == null,
        turn: widget.turn,
        k: context.k,
      ),
      child: SizedBox.square(
        dimension: widget.size,
        child: widget.child == null ? null : Center(child: widget.child),
      ),
    ),
  );
}

class _DayPainter extends CustomPainter {
  _DayPainter({
    required this.fills,
    required this.type,
    required this.target,
    required this.empty,
    required this.turn,
    required this.k,
  }) : super(repaint: fills.moves);

  final SpringRack fills;
  final RimType type;
  final Macros target;
  final bool empty;
  final double turn;
  final KPalette k;

  static const _part = 2 * math.pi / 3;
  static const _gap = .05;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    if (r <= 0) return;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    paintPorcelain(canvas, r);
    canvas.rotate(turn * 2 * math.pi);

    final mid = r * PlateShape.rim;
    final band = r * PlateShape.band;
    final inset = band / 2 / mid + _gap / 2;
    final sweep = _part - inset * 2;
    for (final (i, macro) in Macro.values.indexed) {
      final from = -math.pi / 2 + i * _part + inset;
      canvas.drawPath(
        ringPart(mid, band, from, sweep),
        Paint()..color = bareRim,
      );
      final fill = math.max(0.0, fills[i]);
      final glazed = fill < .006
          ? null
          : _helping(mid, band, from, sweep, fill);
      if (glazed != null) {
        canvas.drawPath(glazed, Paint()..color = macro.glaze(k));
      }
      if (empty && fill < .2) continue;
      _words(canvas, macro, fill, glazed, r, mid, from + sweep / 2, sweep);
    }
    canvas.restore();
  }

  /// How much of a part is glazed. What goes over the target makes it higher.
  Path _helping(
    double mid,
    double band,
    double from,
    double sweep,
    double fill,
  ) {
    final pile = (fill - 1).clamp(0.0, .6) * band * 1.7;
    final middle = mid + pile / 2;
    // A higher pile has rounder ends. They stay inside their part.
    final inset = pile / 2 / middle;
    return ringPart(
      middle,
      band + pile,
      from + inset,
      math.min(fill, 1) * sweep - inset * 2,
    );
  }

  void _words(
    Canvas canvas,
    Macro macro,
    double fill,
    Path? glazed,
    double r,
    double mid,
    double at,
    double sweep,
  ) {
    final goal = macro.of(target).round();
    final grams = (fill * macro.of(target)).round();
    final style = KType.make(
      math.max(11.5, r * .1),
      weight: 700,
      width: 108,
      height: 1,
    );
    final room = sweep * mid;
    final text =
        [
          '${macro.label} $grams of $goal g',
          '$grams of $goal g',
          '$grams g',
        ].firstWhere(
          (t) => type.widthOf(t, style) <= room,
          orElse: () => '$grams g',
        );
    void set(Color color) =>
        type.paint(canvas, text, style.tint(color), radius: mid, angle: at);

    set(Plate.white.onFill.withValues(alpha: .74));
    if (glazed == null) return;
    // Letters change as the glaze passes under them.
    canvas
      ..save()
      ..clipPath(glazed);
    set(macro.onGlaze(k));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DayPainter old) =>
      old.target != target ||
      old.empty != empty ||
      old.turn != turn ||
      old.k != k;
}
