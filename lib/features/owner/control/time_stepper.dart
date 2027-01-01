import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// A time of day between a minus and a plus, half an hour at a time. Hold a
/// button to keep going. The buttons stay where they are, however long the time
/// is to write.
class TimeStepper extends StatelessWidget {
  const TimeStepper({
    super.key,
    required this.minute,
    required this.label,
    required this.onChanged,
    this.min = 0,
    this.max = 1440,
    this.style,
    this.width = 98,
    this.button = 40,
  });

  /// Minutes after midnight.
  final int minute;

  /// What the time is for, for screen readers.
  final String label;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;
  final TextStyle? style;

  /// Room for the time, at a text size of 100%.
  final double width;
  final double button;

  static const step = 30;

  /// Where a step leads. Odd times such as 5:45 go to the next half hour.
  int _after(int direction) => direction < 0
      ? (minute / step).ceil() * step - step
      : (minute / step).floor() * step + step;

  VoidCallback? _go(int direction) {
    final to = _after(direction);
    return to < min || to > max ? null : () => onChanged(to);
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final earlier = _go(-1);
    final later = _go(1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Repeat(
          onStep: earlier,
          child: KIconButton(
            Ph.minus,
            label: 'Earlier $label',
            size: button,
            iconSize: 17,
            onPressed: earlier,
          ),
        ),
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(width),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RollingNumber(
              minute,
              format: (m) => Fmt.minuteOfDay(m.round()),
              mass: Mass.kg5,
              rollIn: false,
              style: style ?? KType.figure.size(19).tint(k.ink),
              semanticLabel: '$label ${Fmt.minuteOfDay(minute)}',
            ),
          ),
        ),
        _Repeat(
          onStep: later,
          child: KIconButton(
            Ph.plus,
            label: 'Later $label',
            size: button,
            iconSize: 17,
            onPressed: later,
          ),
        ),
      ],
    );
  }
}

/// Repeats [onStep] while a finger stays down.
class _Repeat extends StatefulWidget {
  const _Repeat({required this.onStep, required this.child});

  final VoidCallback? onStep;
  final Widget child;

  @override
  State<_Repeat> createState() => _RepeatState();
}

class _RepeatState extends State<_Repeat> {
  Timer? _timer;

  void _start() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 420), () {
      _timer = Timer.periodic(const Duration(milliseconds: 110), (_) {
        final step = widget.onStep;
        if (step == null) return _stop();
        Haptics.fire(Haptic.select);
        step();
      });
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _start(),
    onPointerUp: (_) => _stop(),
    onPointerCancel: (_) => _stop(),
    child: widget.child,
  );
}
