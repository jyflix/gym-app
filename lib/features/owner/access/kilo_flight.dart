import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';

/// A layer above a screen where little plates fly between a switch and the
/// plate of a role.
class KiloFlights extends StatefulWidget {
  const KiloFlights({super.key, required this.child});

  final Widget child;

  @override
  State<KiloFlights> createState() => KiloFlightsState();
}

class _Kilo {
  _Kilo({
    required this.way,
    required this.role,
    required this.from,
    required this.to,
    required this.onLanded,
  });

  final AnimationController way;
  final Role role;
  final Offset from;
  final Offset to;
  final VoidCallback? onLanded;
}

class KiloFlightsState extends State<KiloFlights>
    with TickerProviderStateMixin {
  final _kilos = <_Kilo>[];

  /// Sends a kilo from the middle of one widget to the middle of another.
  /// Returns false when nothing flies, so [onLanded] won't be called.
  bool fly({
    required Role role,
    required BuildContext? from,
    required BuildContext? to,
    VoidCallback? onLanded,
  }) {
    if (Motion.reduced(context)) return false;
    final a = _middle(from);
    final b = _middle(to);
    if (a == null || b == null) return false;
    final kilo = _Kilo(
      way: AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 440),
      ),
      role: role,
      from: a,
      to: b,
      onLanded: onLanded,
    );
    setState(() => _kilos.add(kilo));
    kilo.way.forward().whenComplete(() {
      if (!mounted) return;
      Haptics.fire(onLanded == null ? Haptic.light : Haptic.medium);
      setState(() => _kilos.remove(kilo));
      kilo.way.dispose();
      onLanded?.call();
    });
    return true;
  }

  Offset? _middle(BuildContext? of) {
    final box = of?.findRenderObject();
    final mine = context.findRenderObject();
    if (box is! RenderBox || mine is! RenderBox) return null;
    if (!box.attached || !box.hasSize || !mine.hasSize) return null;
    return mine.globalToLocal(box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  void dispose() {
    for (final k in _kilos) {
      k.way.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      for (final k in _kilos)
        Positioned(
          left: 0,
          top: 0,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: k.way,
                builder: (context, disc) => _place(k, disc),
                child: PlateDisc(
                  plate: k.role.plate,
                  size: _size,
                  detail: PlateDetail.simple,
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  static const _size = 24.0;

  /// Thrown up over the plate and dropped on it, or let go to fall on its
  /// switch.
  Widget _place(_Kilo k, Widget? disc) {
    final rises = k.onLanded != null;
    final t = (rises ? Curves.easeInOutSine : Curves.easeInQuad).transform(
      k.way.value,
    );
    final top = rises ? k.to : k.from;
    final low = rises ? k.from : k.to;
    // Straight above the switch and a little over the plate.
    final bend = Offset(lerpDouble(low.dx, top.dx, .2)!, top.dy - 90);
    final at =
        k.from * ((1 - t) * (1 - t)) +
        bend * (2 * t * (1 - t)) +
        k.to * (t * t);
    final late = ((k.way.value - .78) / .22).clamp(0.0, 1.0);
    return Transform.translate(
      offset: at - const Offset(_size / 2, _size / 2),
      child: Transform.rotate(
        angle: (rises ? -1 : 1) * t * 5,
        child: Opacity(opacity: rises ? 1 : 1 - late, child: disc),
      ),
    );
  }
}
