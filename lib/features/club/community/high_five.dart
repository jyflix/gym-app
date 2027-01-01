import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// Gives a high five. One palm waits; tap, and the other one comes in and they
/// clap, with a little chalk. Tap again to take it back.
class HighFiveButton extends StatefulWidget {
  const HighFiveButton({
    super.key,
    required this.count,
    required this.given,
    required this.onTap,
    required this.to,
    this.onFloor = false,
  });

  final int count;
  final bool given;
  final VoidCallback onTap;

  /// Who gets it, for screen readers.
  final String to;

  /// Colours for the dark floor.
  final bool onFloor;

  @override
  State<HighFiveButton> createState() => _HighFiveButtonState();
}

class _HighFiveButtonState extends State<HighFiveButton>
    with SingleTickerProviderStateMixin {
  static const _hands = Size(38, 30);

  /// 0 is one waiting palm, 1 is two palms together. In between the second one
  /// is on its way.
  late final AnimationController _clap = AnimationController(
    vsync: this,
    value: widget.given ? 1 : 0,
    duration: const Duration(milliseconds: 620),
    reverseDuration: const Duration(milliseconds: 220),
  )..addListener(_contact);
  final _palms = GlobalKey();
  bool _met = true;

  /// When the palms touch.
  static const _hit = .42;

  @override
  void didUpdateWidget(HighFiveButton old) {
    super.didUpdateWidget(old);
    if (old.given == widget.given) return;
    if (Motion.reduced(context)) {
      _clap.value = widget.given ? 1 : 0;
      return;
    }
    if (widget.given) {
      _met = false;
      _clap.forward(from: 0);
    } else {
      _clap.reverse();
    }
  }

  void _contact() {
    if (_met || _clap.value < _hit) return;
    _met = true;
    final at = _palms.currentContext;
    if (at != null) ChalkLayer.clapFrom(at, power: .32);
  }

  @override
  void dispose() {
    _clap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final given = widget.given;
    final base = widget.onFloor ? k.floorRaised : k.sunken;
    final ink = given
        ? k.onAccent
        : widget.onFloor
        ? k.onFloor
        : k.ink;
    return Pressable(
      onTap: widget.onTap,
      selected: given,
      haptic: given ? Haptic.light : Haptic.none,
      scale: .92,
      radius: 22,
      label: given
          ? 'You gave ${widget.to} a high five, ${widget.count} in total'
          : 'Give ${widget.to} a high five, ${widget.count} so far',
      child: SpringBuilder(
        to: given ? 1 : 0,
        mass: Mass.kg1,
        builder: (context, v, child) => Container(
          height: 44,
          padding: const EdgeInsets.only(left: 9, right: 15),
          decoration: BoxDecoration(
            color: Color.lerp(base, k.accent, v.clamp(0, 1)),
            borderRadius: BorderRadius.circular(22),
          ),
          child: child,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.fromSize(
              key: _palms,
              size: _hands,
              child: AnimatedBuilder(
                animation: _clap,
                builder: (context, _) => _Palms(
                  t: _clap.value,
                  color: ink,
                  behind: given ? k.accent : base,
                ),
              ),
            ),
            const H(4),
            RollingNumber(
              widget.count,
              style: KType.label.size(15).tint(ink),
              mass: Mass.kg5,
              rollIn: false,
            ),
          ],
        ),
      ),
    );
  }
}

class _Palms extends StatelessWidget {
  const _Palms({required this.t, required this.color, required this.behind});

  final double t;
  final Color color;

  /// Ground colour, to cut the palm in front out of the one behind it.
  final Color behind;

  static const _size = 25.0;

  @override
  Widget build(BuildContext context) {
    const hit = _HighFiveButtonState._hit;
    final near = (t / hit).clamp(0.0, 1.0);
    final after = ((t - hit) / (1 - hit)).clamp(0.0, 1.0);
    // Both palms swing out, rush in, hit, and settle with a small rebound.
    final wind = math.sin(near * math.pi * .9) * (1 - near);
    final arrive = Curves.easeInCubic.transform(near);
    final bounce = math.sin(after * math.pi * 2) * (1 - after);
    final squeeze = math.sin((after / .35).clamp(0, 1) * math.pi) * .16;

    Widget palm({
      required bool left,
      required double dx,
      required double tilt,
      double grown = 1,
    }) {
      final side = left ? -1.0 : 1.0;
      Widget icon(Color c, double size) => Icon(
        Ph.handPalmFill,
        size: size,
        color: c,
        textDirection: TextDirection.ltr,
      );
      return Center(
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..translateByDouble(side * dx, 0, 0, 1)
            ..rotateZ(side * tilt)
            ..scaleByDouble(side * (1 - squeeze) * grown, grown, 1, 1),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!left && near > .9) icon(behind, _size + 4.5),
              icon(color, _size),
            ],
          ),
        ),
      );
    }

    final together = -.17 + .1 * bounce;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (t > 0)
          Opacity(
            opacity: (near * 2.5).clamp(0, 1),
            child: palm(
              left: true,
              dx: 7 + 8 * (1 - arrive) + 1.5 * bounce,
              tilt: together + 1.1 * (1 - arrive),
              grown: .55 + .45 * near,
            ),
          ),
        palm(
          left: false,
          dx: 7 * arrive + 5 * wind + 1.5 * bounce,
          tilt: together * arrive + .7 * wind,
        ),
      ],
    );
  }
}
