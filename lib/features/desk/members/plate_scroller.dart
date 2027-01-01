import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A scrollbar with weight: a plate on a steel rail that rolls along while the
/// list moves and shows the letter you are at. Take it with your thumb to fly
/// through the alphabet.
class PlateScroller extends StatefulWidget {
  const PlateScroller({
    super.key,
    required this.controller,
    required this.letterAt,
    this.label = 'Scroll through the alphabet',
  });

  final ScrollController controller;

  /// What the plate says at a scroll offset. Empty leaves it plain.
  final String Function(double offset) letterAt;
  final String label;

  @override
  State<PlateScroller> createState() => _PlateScrollerState();
}

class _PlateScrollerState extends State<PlateScroller>
    with TickerProviderStateMixin {
  static const _size = 46.0;
  static const _rail = 5.0;

  /// Whether the plate is there: 0 off the screen, 1 on the rail.
  late final AnimationController _shown = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// How much bigger it is in your hand.
  late final AnimationController _held = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );
  Timer? _rest;
  bool _holding = false;
  String _letter = '';
  double _length = 1;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_moved);
  }

  @override
  void didUpdateWidget(PlateScroller old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_moved);
    widget.controller.addListener(_moved);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_moved);
    _rest?.cancel();
    _shown.dispose();
    _held.dispose();
    super.dispose();
  }

  ScrollPosition? get _position {
    final c = widget.controller;
    final p = c.hasClients ? c.positions.first : null;
    return p != null && p.hasContentDimensions && p.maxScrollExtent > 0
        ? p
        : null;
  }

  double get _share {
    final p = _position;
    return p == null ? 0 : (p.pixels / p.maxScrollExtent).clamp(0, 1);
  }

  void _go(AnimationController c, double to, Mass mass) =>
      Motion.reduced(context) ? c.value = to : c.springTo(to, mass: mass);

  void _moved() {
    if (!mounted) return;
    final offset = widget.controller.offset;
    final letter = widget.letterAt(offset);
    setState(() {
      if (_holding && letter != _letter) Haptics.fire(Haptic.select);
      _letter = letter;
    });
    if (offset < 90 && !_holding) return _hide();
    if (_shown.value < .5) _go(_shown, 1, Mass.kg5);
    _rest?.cancel();
    if (!_holding) _rest = Timer(const Duration(milliseconds: 1300), _hide);
  }

  void _hide() {
    _rest?.cancel();
    if (!mounted || _shown.value == 0) return;
    if (Motion.reduced(context)) {
      _shown.value = 0;
    } else {
      _shown.animateTo(0, duration: Motion.base, curve: Motion.exit);
    }
  }

  void _take(_) {
    _rest?.cancel();
    Haptics.fire(Haptic.medium);
    setState(() => _holding = true);
    _go(_held, 1, Mass.kg5);
  }

  void _drag(DragUpdateDetails d) {
    final p = _position;
    if (p == null) return;
    final by = d.delta.dy / math.max(1, _length) * p.maxScrollExtent;
    widget.controller.jumpTo((p.pixels + by).clamp(0, p.maxScrollExtent));
  }

  void _letGo([_]) {
    setState(() => _holding = false);
    _go(_held, 0, Mass.kg5);
    _rest?.cancel();
    _rest = Timer(const Duration(milliseconds: 900), _hide);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        _length = box.maxHeight - _size;
        final y = _length * _share;
        return AnimatedBuilder(
          animation: Listenable.merge([_shown, _held]),
          builder: (context, _) {
            final shown = _shown.value;
            final held = _held.value;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (shown > .01)
                  Positioned(
                    right: 3 - 10 * (1 - shown),
                    top: 0,
                    bottom: 0,
                    width: _rail,
                    child: Opacity(
                      opacity: shown.clamp(0, 1),
                      child: const _Rail(),
                    ),
                  ),
                Positioned(
                  right: 8 - (_size + 14) * (1 - shown) + 26 * held,
                  top: y,
                  child: IgnorePointer(
                    ignoring: shown < .5,
                    child: Semantics(
                      label: widget.label,
                      value: _letter,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragStart: _take,
                        onVerticalDragUpdate: _drag,
                        onVerticalDragEnd: _letGo,
                        onVerticalDragCancel: _letGo,
                        child: Transform.scale(
                          scale: 1 + .46 * held,
                          alignment: Alignment.centerRight,
                          child: PlateDisc(
                            plate: k.plate,
                            size: _size,
                            detail: PlateDetail.simple,
                            turn: y / (math.pi * _size),
                            child: Text(
                              _letter,
                              textScaler: TextScaler.noScaling,
                              style: KType.heading
                                  .size(19)
                                  .weight(800)
                                  .tint(k.plate.onFill),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// A steel bar standing upright.
class _Rail extends StatelessWidget {
  const _Rail();

  @override
  Widget build(BuildContext context) {
    final steel = Plate.steel.fill;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(3),
        gradient: LinearGradient(
          colors: [
            Color.lerp(steel, Colors.white, .6)!,
            steel,
            Color.lerp(steel, Colors.black, .4)!,
          ],
        ),
      ),
    );
  }
}
