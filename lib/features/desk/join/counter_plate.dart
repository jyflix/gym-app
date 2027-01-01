import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// The plate of someone who is about to join, waiting behind the counter. Every
/// letter of their name is cast into it while you type.
class CounterPlate extends StatelessWidget {
  const CounterPlate({
    super.key,
    required this.name,
    required this.bottom,
    this.plateKey,
  });

  /// Their first name, as far as it is known.
  final String name;
  final String bottom;

  /// To find out where the plate is when it comes up.
  final GlobalKey? plateKey;

  static const size = 228.0;

  /// How much of it looks over the counter.
  static const _visible = 116.0;

  /// The gap and the shoulder that [KScreen] puts below its hero.
  static const _counter = 46.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _visible,
    child: ClipRect(
      clipper: const _DownTo(_visible + _counter),
      child: OverflowBox(
        maxHeight: size,
        minHeight: size,
        alignment: Alignment.topCenter,
        child: _Cast(
          letters: name.length,
          child: PlateDisc(
            key: plateKey,
            plate: Plate.white,
            size: size,
            top: name.isEmpty ? null : name.toUpperCase(),
            bottom: bottom,
          ),
        ),
      ),
    ),
  );
}

/// Gives the plate a knock with every letter.
class _Cast extends StatefulWidget {
  const _Cast({required this.letters, required this.child});

  final int letters;
  final Widget child;

  @override
  State<_Cast> createState() => _CastState();
}

class _CastState extends State<_Cast> with SingleTickerProviderStateMixin {
  late final AnimationController _knock = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  @override
  void didUpdateWidget(_Cast old) {
    super.didUpdateWidget(old);
    if (old.letters == widget.letters || Motion.reduced(context)) return;
    _knock.springTo(0, mass: Mass.kg5, velocity: 2.6);
  }

  @override
  void dispose() {
    _knock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _knock,
    builder: (context, child) =>
        Transform.translate(offset: Offset(0, 34 * _knock.value), child: child),
    child: widget.child,
  );
}

class _DownTo extends CustomClipper<Rect> {
  const _DownTo(this.bottom);

  final double bottom;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -200, size.width, bottom);

  @override
  bool shouldReclip(_DownTo old) => old.bottom != bottom;
}
