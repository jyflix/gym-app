import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'steel_edge.dart';

/// A slab of steel with two sides. It tilts away under a finger, its rim
/// catches the light, and a tap or a flick turns it over.
///
/// Both sides are laid out at [PassCard.size] and scaled to the room there is,
/// like a printed card.
class PassCard extends StatefulWidget {
  const PassCard({
    super.key,
    required this.front,
    required this.back,
    required this.showBack,
    required this.onTurn,
    required this.label,
  });

  final Widget front;
  final Widget back;
  final bool showBack;

  /// Called when someone turns the card over.
  final VoidCallback onTurn;

  /// What is on the side that shows, for screen readers.
  final String label;

  static const size = Size(330, 424);

  /// Thickness of the steel rim around both sides.
  static const rim = 13.0;

  /// The room inside the rim.
  static const face = Size(330 - 2 * rim, 424 - 2 * rim);

  @override
  State<PassCard> createState() => _PassCardState();
}

class _PassCardState extends State<PassCard> with TickerProviderStateMixin {
  static const _radius = 30.0;
  static const _thick = 9.0;
  static const _layers = 7;

  /// Where the finger pushes, -1 to 1 from the middle. Zero when nobody does.
  late final _pushX = AnimationController.unbounded(vsync: this, value: 0);
  late final _pushY = AnimationController.unbounded(vsync: this, value: 0);

  /// Half turns. Odd numbers show the back.
  late final _turn = AnimationController.unbounded(
    vsync: this,
    value: widget.showBack ? 1 : 0,
  );
  late final _light = ValueNotifier(const Offset(.2, .05));
  late final Ticker _ticker = createTicker(_drift);
  late final _moving = Listenable.merge([_pushX, _pushY, _turn]);
  Offset? _finger;
  int _way = 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _ticker.stop();
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void didUpdateWidget(PassCard old) {
    super.didUpdateWidget(old);
    if (old.showBack == widget.showBack) return;
    var to = _turn.value.round() + _way;
    if (to.isOdd != widget.showBack) to += _way;
    Motion.reduced(context)
        ? _turn.value = to.toDouble()
        : _turn.springTo(to.toDouble(), mass: Mass.kg25);
    _way = 1;
  }

  /// The light wanders along the rim by itself and comes to a finger at once.
  void _drift(Duration t) {
    final s = t.inMicroseconds / 1e6;
    final to =
        _finger ??
        Offset(
          .5 + .62 * math.sin(s * .62 - 1.1),
          .5 - .58 * math.cos(s * .62 - .5),
        );
    _light.value = Offset.lerp(_light.value, to, _finger == null ? .045 : .2)!;
  }

  void _push(Offset at) {
    _finger = Offset(
      (at.dx / PassCard.size.width).clamp(-.1, 1.1),
      (at.dy / PassCard.size.height).clamp(-.1, 1.1),
    );
    if (Motion.reduced(context)) return;
    _pushX.springTo(_finger!.dx * 2 - 1, mass: Mass.kg5);
    _pushY.springTo(_finger!.dy * 2 - 1, mass: Mass.kg5);
  }

  void _letGo() {
    _finger = null;
    _pushX.springTo(0, mass: Mass.kg15);
    _pushY.springTo(0, mass: Mass.kg15);
  }

  void _flick(DragEndDetails d) {
    _letGo();
    final v = d.velocity.pixelsPerSecond.dx;
    if (v.abs() < 420) return;
    _way = v > 0 ? -1 : 1;
    _flip();
  }

  /// The side that is pushed goes back, and the card keeps turning that way.
  void _tap() {
    _way = _pushX.value > 0 ? -1 : 1;
    _flip();
  }

  void _flip() {
    Haptics.fire(Haptic.medium);
    widget.onTurn();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _pushX.dispose();
    _pushY.dispose();
    _turn.dispose();
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final front = _Side(light: _light, child: widget.front);
    final back = _Side(light: _light, child: widget.back);
    return Semantics(
      container: true,
      button: true,
      label: widget.label,
      hint: 'Double tap to turn it over',
      onTap: _flip,
      excludeSemantics: true,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: PassCard.size,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tap,
            onPanDown: (d) => _push(d.localPosition),
            onPanUpdate: (d) => _push(d.localPosition),
            onPanEnd: _flick,
            onPanCancel: _letGo,
            child: AnimatedBuilder(
              animation: _moving,
              builder: (context, _) => _slab(front, back),
            ),
          ),
        ),
      ),
    );
  }

  Widget _slab(Widget front, Widget back) {
    final around = _turn.value * math.pi - _pushX.value * .27;
    final over = _pushY.value * .2;
    final facing = math.cos(around) >= 0;

    Widget layer(
      Object key,
      double depth,
      Widget child, {
      bool mirrored = false,
    }) {
      final m = Matrix4.identity()
        ..setEntry(3, 2, .0011)
        ..rotateX(over)
        ..rotateY(around)
        ..translateByDouble(0, 0, depth, 1);
      if (mirrored) m.rotateY(math.pi);
      return Positioned.fill(
        // Layers come and go, but the sides keep their state.
        key: ValueKey(key),
        child: Transform(
          transform: m,
          alignment: Alignment.center,
          child: child,
        ),
      );
    }

    final flat =
        math.sin(around).abs() < .001 && over.abs() < .001 && _finger == null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        layer('shade', 0, const _Shade()),
        // The thickness of the steel, from the far side to the near one.
        if (!flat)
          for (var i = 0; i <= _layers; i++)
            layer(
              i,
              (facing ? .5 - i / _layers : i / _layers - .5) * _thick,
              const _Slice(radius: _radius),
            ),
        facing
            ? layer('front', -_thick / 2, front)
            : layer('back', _thick / 2, back, mirrored: true),
      ],
    );
  }
}

/// One side: its content, framed by the rim.
class _Side extends StatelessWidget {
  const _Side({required this.light, required this.child});

  final ValueNotifier<Offset> light;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Padding(
        padding: const EdgeInsets.all(PassCard.rim - 1),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(
            _PassCardState._radius - PassCard.rim + 1,
          ),
          child: RepaintBoundary(child: child),
        ),
      ),
      SteelEdge(
        light: light,
        width: PassCard.rim,
        radius: _PassCardState._radius,
      ),
    ],
  );
}

/// A cut through the card. A few of them behind each other look solid.
class _Slice extends StatelessWidget {
  const _Slice({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final steel = Plate.steel.fill;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, -.975),
          tileMode: TileMode.repeated,
          colors: [
            Color.lerp(steel, Colors.white, .25)!,
            Color.lerp(steel, Colors.black, .45)!,
          ],
        ),
      ),
    );
  }
}

/// The shadow the card throws on the floor.
class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(_PassCardState._radius),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .55),
          blurRadius: 38,
          offset: const Offset(0, 22),
        ),
      ],
    ),
  );
}
