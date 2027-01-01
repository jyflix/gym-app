import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart' hide Split;

import '../../../core/core.dart';
import '../plate/macro.dart';
import '../plate/porcelain.dart';
import '../plate/split_plate.dart';
import '../plate/spring_rack.dart';
import 'split.dart';

/// A day's energy as a plate that is shared out by hand. A steel grip lies on
/// each border between protein, carbs and fat. Drag one, and what one part
/// gains its neighbour gives, with the grams on the rim counting along.
///
/// A new [split] from elsewhere makes the whole plate swing over.
class MixPlate extends StatefulWidget {
  const MixPlate({
    super.key,
    required this.split,
    required this.kcal,
    required this.size,
    this.onSplit,
  });

  final Split split;
  final double kcal;
  final double size;

  /// Null makes it a plate to look at, without grips.
  final ValueChanged<Split>? onSplit;

  @override
  State<MixPlate> createState() => _MixPlateState();
}

class _MixPlateState extends State<MixPlate> with TickerProviderStateMixin {
  /// Where protein starts, and where protein, carbs and fat end, in turns.
  late final _rim = SpringRack(this, const [0, 0, 0, 0]);

  /// Size of the grips: 0 is not there yet, more than 1 is in someone's hand.
  late final _grips = SpringRack(this, const [0, 0, 0]);
  late final _moves = Listenable.merge([_rim.moves, _grips.moves]);
  final _type = RimType();
  Timer? _wait;
  bool _served = false;

  /// The border in hand, and how the plate was when it was picked up.
  int? _held;
  Split _was = const Split([.3, .4, .3]);
  double _angle = 0;
  double _turned = 0;

  /// Whole turns the plate has made, so it never unwinds.
  double _laps = 0;

  double get _r => widget.size / 2;

  List<double> get _aim => [
    widget.split.start + _laps,
    for (final e in widget.split.ends) e + _laps,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_served) return;
    _served = true;
    final still = Motion.reduced(context);
    _rim.aim(_aim, still: still);
    if (still) return _land();
    _wait = Timer(const Duration(milliseconds: 420), _land);
  }

  /// The grips land once the plate is full.
  void _land() {
    if (!mounted) return;
    _grips.aim(
      [for (var i = 0; i < 3; i++) i == _held ? 1.24 : 1],
      mass: Mass.kg5,
      still: Motion.reduced(context),
    );
  }

  @override
  void didUpdateWidget(MixPlate old) {
    super.didUpdateWidget(old);
    if (old.split == widget.split) return;
    if (_held != null) return _rim.place(_aim);
    _laps = (_rim[0] - widget.split.start).roundToDouble();
    _rim.aim(_aim, still: Motion.reduced(context));
  }

  @override
  void dispose() {
    _wait?.cancel();
    _rim.dispose();
    _grips.dispose();
    _type.dispose();
    super.dispose();
  }

  /// Clockwise from the top, in turns.
  double _turnAt(Offset p) {
    final d = p - Offset(_r, _r);
    return math.atan2(d.dy, d.dx) / (2 * math.pi) + .25;
  }

  /// The grip under a finger.
  int? _gripAt(Offset p) {
    int? best;
    var near = 34.0;
    for (var i = 0; i < 3; i++) {
      final at =
          Offset(_r, _r) +
          Offset.fromDirection(
            (_rim[i + 1] - .25) * 2 * math.pi,
            _r * PlateShape.rim,
          );
      final away = (p - at).distance;
      if (away < near) (best, near) = (i, away);
    }
    return best;
  }

  void _grab(DragDownDetails d) {
    final grip = _gripAt(d.localPosition);
    if (grip == null) return;
    Haptics.fire(Haptic.light);
    setState(() => _held = grip);
    _was = widget.split;
    _turned = 0;
    _angle = _turnAt(d.localPosition);
    _land();
  }

  void _drag(DragUpdateDetails d) {
    final held = _held;
    if (held == null || widget.onSplit == null) return;
    // Right at the middle, a hair's breadth would be half a turn.
    if ((d.localPosition - Offset(_r, _r)).distance < _r * .2) return;
    final at = _turnAt(d.localPosition);
    final by = at - _angle;
    _turned += by - by.roundToDouble();
    _angle = at;
    final next = _was.push(held, _turned);
    if (next == widget.split) return;
    if (!_sameShares(next, widget.split)) Haptics.fire(Haptic.select);
    widget.onSplit!(next);
  }

  void _release() {
    if (_held == null) return;
    setState(() => _held = null);
    _land();
  }

  static bool _sameShares(Split a, Split b) => [
    for (final m in Macro.values)
      (a.of(m) * 100).round() - (b.of(m) * 100).round(),
  ].every((d) => d == 0);

  /// Grams as the rim shows them right now. On the way they follow the arcs.
  List<String> get _words {
    final aim = _aim;
    final settled = [
      for (var i = 0; i < 4; i++) (_rim[i] - aim[i]).abs() < .0005,
    ].every((s) => s);
    final target = widget.split.gramsFor(widget.kcal);
    return [
      for (final m in Macro.values)
        '${(settled ? m.of(target) : math.max(0, _rim[m.index + 1] - _rim[m.index]) * widget.kcal / m.kcalPerGram).round()} g ${m.word}',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final target = widget.split.gramsFor(widget.kcal);
    final held = _held;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: [
        '${Fmt.number(widget.kcal.round())} kilocalories a day',
        for (final m in Macro.values)
          '${m.word} ${m.of(target).round()} grams, ${widget.split.percentOf(m)} percent',
      ].join(', '),
      child: RawGestureDetector(
        gestures: {
          if (widget.onSplit != null)
            _GripDrag: GestureRecognizerFactoryWithHandlers<_GripDrag>(
              () => _GripDrag(debugOwner: this),
              (g) => g
                ..finds = ((p) => _held == null && _gripAt(p) != null)
                ..onDown = _grab
                ..onUpdate = _drag
                ..onEnd = ((_) => _release())
                ..onCancel = _release,
            ),
        },
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _moves,
            builder: (context, child) => CustomPaint(
              size: Size.square(widget.size),
              painter: SplitPainter(
                start: _rim[0],
                ends: [_rim[1], _rim[2], _rim[3]],
                k: context.k,
                type: _type,
                words: _words,
                margin: 30,
              ),
              foregroundPainter: widget.onSplit == null
                  ? null
                  : _GripPainter(
                      at: [_rim[1], _rim[2], _rim[3]],
                      scale: _grips.values,
                    ),
              child: child,
            ),
            child: SizedBox.square(
              dimension: widget.size,
              child: Center(
                child: SizedBox(
                  width: widget.size * .6,
                  child: AnimatedSwitcher(
                    duration: Motion.base,
                    reverseDuration: const Duration(milliseconds: 90),
                    switchInCurve: Motion.enter,
                    child: held == null
                        ? _Energy(
                            key: const ValueKey('energy'),
                            kcal: widget.kcal,
                            size: widget.size,
                          )
                        : _Trade(
                            key: ValueKey(held),
                            split: widget.split,
                            border: held,
                            size: widget.size,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Takes a finger that lands on a grip at once, so the page does not scroll
/// away under it. Everywhere else the page scrolls as always.
class _GripDrag extends PanGestureRecognizer {
  _GripDrag({super.debugOwner});

  bool Function(Offset at) finds = (_) => false;

  @override
  bool isPointerAllowed(PointerEvent event) =>
      finds(event.localPosition) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _Energy extends StatelessWidget {
  const _Energy({super.key, required this.kcal, required this.size});

  final double kcal;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: RollingNumber(
          kcal.round(),
          format: Fmt.number,
          mass: Mass.kg15,
          rollIn: false,
          style: KType.hero.size(size * .19).tint(Plate.white.onFill),
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          'kcal a day',
          style: KType.label.tint(Plate.steel.inkOnLight),
        ),
      ),
    ],
  );
}

/// The two parts that share the border in hand: one gains what the other gives.
class _Trade extends StatelessWidget {
  const _Trade({
    super.key,
    required this.split,
    required this.border,
    required this.size,
  });

  final Split split;
  final int border;
  final double size;

  @override
  Widget build(BuildContext context) {
    final after = Macro.values[border];
    final before = Macro.values[(border + 1) % 3];
    // The same side as on the rim, as good as it goes.
    final parts = after.index < before.index
        ? [after, before]
        : [before, after];
    return Row(
      children: [
        for (final m in parts)
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RollingNumber(
                      split.percentOf(m),
                      format: (v) => '${v.round()}%',
                      mass: Mass.kg1,
                      rollIn: false,
                      style: KType.figure
                          .size(size * .115)
                          .tint(Plate.white.onFill),
                    ),
                    Text(
                      m.label,
                      style: KType.label.tint(Plate.steel.inkOnLight),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// A short steel bar across each border, knurled so it can't slip.
class _GripPainter extends CustomPainter {
  const _GripPainter({required this.at, required this.scale});

  /// Angles in turns from the top.
  final List<double> at;
  final List<double> scale;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    if (r <= 0) return;
    final long = r * .31;
    final wide = math.max(12.0, r * .098);
    final bar = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: wide, height: long),
      Radius.circular(wide / 2),
    );
    final steel = Plate.steel.fill;
    final metal = Paint()
      ..shader = ui.Gradient.linear(
        Offset(-wide / 2, 0),
        Offset(wide / 2, 0),
        [
          Color.lerp(steel, Colors.white, .8)!,
          steel,
          Color.lerp(steel, Colors.black, .5)!,
        ],
        const [0, .5, 1],
      );
    final cut = Paint()
      ..color = Colors.black.withValues(alpha: .34)
      ..strokeWidth = .9;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Plate.white.fill;
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2);
    for (var i = 0; i < at.length; i++) {
      if (scale[i] <= .01) continue;
      canvas
        ..save()
        ..rotate(at[i] * 2 * math.pi)
        ..translate(0, -r * PlateShape.rim)
        ..scale(scale[i])
        ..drawRRect(
          bar.inflate(1).shift(const Offset(0, 2)),
          Paint()
            ..color = Colors.black.withValues(alpha: .36)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        )
        ..drawRRect(bar, metal)
        ..save()
        ..clipRect(
          Rect.fromCenter(center: Offset.zero, width: wide, height: long * .62),
        );
      for (var y = -long * .6; y < long * .5; y += 3.6) {
        canvas
          ..drawLine(Offset(-wide / 2, y), Offset(wide / 2, y + wide), cut)
          ..drawLine(Offset(wide / 2, y), Offset(-wide / 2, y + wide), cut);
      }
      canvas
        ..restore()
        ..drawRRect(bar, edge)
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GripPainter old) => true;
}
