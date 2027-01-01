import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/role_style.dart';
import '../../core/core.dart';
import '../../core/widgets/avatar.dart';
import '../../data/data.dart';

/// Your portrait in the plate of your role.
///
/// The plate rolls in to meet the portrait. Tap it and it swings, flick it and
/// it spins until it stands upright again.
class MePlate extends StatefulWidget {
  const MePlate({
    super.key,
    required this.person,
    required this.size,
    this.heroTag,
  });

  final Person person;
  final double size;

  /// Tag of the small portrait that flies into this one.
  final Object? heroTag;

  @override
  State<MePlate> createState() => _MePlateState();
}

class _MePlateState extends State<MePlate> with TickerProviderStateMixin {
  /// Share of the plate that the hole in the middle takes.
  static const _hole = .505;

  /// Distance from its place while it rolls in, in plate widths.
  late final AnimationController _roll = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// Turns made by hand.
  late final AnimationController _spin = AnimationController.unbounded(
    vsync: this,
    value: 0,
  )..addListener(_click);
  late final Listenable _moves = Listenable.merge([_roll, _spin]);
  bool _started = false;
  int _notch = 0;

  double get _circle => math.pi * widget.size;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) return;
    _roll
      ..value = MediaQuery.sizeOf(context).width / widget.size * .5 + .5
      ..springTo(0, mass: Mass.kg25);
  }

  /// Six clicks a turn, one for every bolt.
  void _click() {
    final notch = (_spin.value * 6).floor();
    if (notch == _notch) return;
    _notch = notch;
    Haptics.fire(Haptic.select);
  }

  void _settle(double speed) {
    // Letters have to stand upright in the end.
    final target = (_spin.value + speed * .42).roundToDouble();
    if (Motion.reduced(context)) {
      _spin.value = target;
      return;
    }
    final ms = (820 + speed.abs() * 260).clamp(820, 2400).round();
    _spin.animateWith(
      SpringSimulation(
        SpringDescription.withDurationAndBounce(
          duration: Duration(milliseconds: ms),
          bounce: .24,
        ),
        _spin.value,
        target,
        speed,
        snapToEnd: true,
        tolerance: const Tolerance(distance: .0008, velocity: .004),
      ),
    );
  }

  void _nudge() {
    Haptics.fire(Haptic.medium);
    if (Motion.reduced(context)) return;
    _spin.animateWith(
      SpringSimulation(
        Mass.kg25.spring,
        _spin.value,
        _spin.value.roundToDouble(),
        1.5,
        snapToEnd: true,
        tolerance: const Tolerance(distance: .0008, velocity: .004),
      ),
    );
  }

  @override
  void dispose() {
    _roll.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.person.role;
    final size = widget.size;
    return SizedBox(
      height: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Semantics(
            button: true,
            label: '${role.label} plate, ${role.plate.kg} kilos',
            onTap: _nudge,
            excludeSemantics: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _nudge,
              onHorizontalDragStart: (_) => _spin.stop(),
              onHorizontalDragUpdate: (d) =>
                  _spin.value += d.delta.dx / _circle,
              onHorizontalDragEnd: (d) =>
                  _settle(d.velocity.pixelsPerSecond.dx / _circle),
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _moves,
                  // The dark edge of the hole the portrait will look out of.
                  child: SizedBox.square(
                    dimension: size * _hole,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: context.k.floor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  builder: (context, child) => Transform.translate(
                    offset: Offset(_roll.value * size, 0),
                    child: PlateDisc(
                      plate: role.plate,
                      size: size,
                      top: role.plateText,
                      bottom: role.kg,
                      turn: _spin.value + _roll.value * size / _circle,
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Stands still, so the plate can roll in around it.
          Hero(
            tag: widget.heroTag ?? 'me',
            child: LivingAvatar(
              look: widget.person.look,
              size: size * _hole - 10,
              label: widget.person.name,
            ),
          ),
        ],
      ),
    );
  }
}
