import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A number in a slot with a plus above and a minus below. Several fit next to
/// each other where there is no room for a row of steppers, and the digits roll
/// the way you push them. Hold a button to keep going.
class TallStepper extends StatelessWidget {
  const TallStepper({
    super.key,
    required this.value,
    required this.less,
    required this.more,
    required this.onChanged,
    required this.label,
    required this.unit,
    this.format,
    this.onFloor = false,
    this.size = 20,
  });

  final num value;

  /// One step down and one step up. Null where it ends.
  final num? less;
  final num? more;
  final ValueChanged<num> onChanged;

  /// What is being set, for screen readers.
  final String label;

  /// Small word under the number.
  final String unit;
  final String Function(num value)? format;

  /// Colours for the dark floor, or for a card.
  final bool onFloor;

  /// Height of the digits.
  final double size;

  String _words(num v) => '${format?.call(v) ?? KStepper.plain(v)} $unit';

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final ink = onFloor ? k.onFloor : k.ink;
    final quiet = onFloor ? k.onFloorMuted : k.muted;
    return Semantics(
      container: true,
      slider: true,
      label: label,
      value: _words(value),
      increasedValue: more == null ? null : _words(more!),
      decreasedValue: less == null ? null : _words(less!),
      onIncrease: more == null ? null : () => onChanged(more!),
      onDecrease: less == null ? null : () => onChanged(less!),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: onFloor ? k.floorRaised : k.sunken,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Push(
              Ph.plus,
              label: 'More $label',
              color: ink,
              onStep: more == null ? null : () => onChanged(more!),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ExcludeSemantics(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RollingNumber(
                    value,
                    format: format ?? KStepper.plain,
                    style: KType.figure.size(size).tint(ink),
                    mass: Mass.kg5,
                    rollIn: false,
                  ),
                ),
              ),
            ),
            ExcludeSemantics(
              child: Text(
                unit,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: KType.micro.tint(quiet),
              ),
            ),
            _Push(
              Ph.minus,
              label: 'Less $label',
              color: ink,
              onStep: less == null ? null : () => onChanged(less!),
            ),
          ],
        ),
      ),
    );
  }
}

/// Half of the slot. Keeps stepping while it is held, slowly at first.
class _Push extends StatefulWidget {
  const _Push(
    this.icon, {
    required this.label,
    required this.color,
    required this.onStep,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onStep;

  @override
  State<_Push> createState() => _PushState();
}

class _PushState extends State<_Push> {
  Timer? _repeat;

  /// Steps made while holding. The tap at the end doesn't add another one.
  int _count = 0;

  void _hold(int wait) {
    _repeat?.cancel();
    _repeat = Timer(Duration(milliseconds: wait), () {
      if (widget.onStep == null) return;
      _count++;
      Haptics.fire(Haptic.select);
      widget.onStep!();
      _hold(_count > 8 ? 60 : 110);
    });
  }

  void _down(PointerDownEvent _) {
    _count = 0;
    if (widget.onStep != null) _hold(420);
  }

  void _up(PointerEvent _) => _repeat?.cancel();

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.onStep;
    return Listener(
      onPointerDown: _down,
      onPointerUp: _up,
      onPointerCancel: _up,
      child: Pressable(
        onTap: step == null ? null : () => _count == 0 ? step() : null,
        haptic: Haptic.select,
        scale: .86,
        radius: 16,
        label: widget.label,
        child: SizedBox(
          height: 46,
          child: Icon(
            widget.icon,
            size: 18,
            color: step == null
                ? widget.color.withValues(alpha: .28)
                : widget.color,
          ),
        ),
      ),
    );
  }
}
