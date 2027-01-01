import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// Time that is left, as big as the screen allows: "1 h 10 min", "42 min", and
/// running seconds for the last five minutes.
class Countdown extends StatelessWidget {
  const Countdown(this.left, {super.key, this.size = 62});

  final Duration left;
  final double size;

  /// From here on every second counts.
  static const closing = Duration(minutes: 5);

  /// How often a countdown this long has to be drawn again.
  static Duration stepFor(Duration left) => left > closing || left.isNegative
      ? const Duration(minutes: 1)
      : const Duration(seconds: 1);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final number = KType.hero.size(size).tint(k.onFloor);
    final unit = KType.title.size(size * .32).tint(k.onFloorMuted);

    Widget roll(int v, {int width = 1}) => RollingNumber(
      v,
      style: number,
      format: (v) => '$v'.padLeft(width, '0'),
      mass: Mass.kg25,
      semanticLabel: '',
    );
    Widget word(String text) => Padding(
      padding: EdgeInsets.only(
        left: size * .07,
        right: size * .14,
        bottom: size * .09,
      ),
      child: Text(text, style: unit),
    );

    final seconds = left.isNegative ? 0 : left.inSeconds;
    // Full minutes, rounded up: at 59 min 30 s it still says an hour.
    final minutes = (seconds / 60).ceil();
    final List<Widget> parts;
    final String words;
    if (left <= closing) {
      parts = [
        roll(seconds ~/ 60),
        Text(':', style: number),
        roll(seconds % 60, width: 2),
      ];
      words = Fmt.clockTime(Duration(seconds: seconds));
    } else if (minutes < 60) {
      parts = [roll(minutes), word('min')];
      words = '$minutes minutes';
    } else {
      final rest = minutes % 60;
      parts = [
        roll(minutes ~/ 60),
        word('h'),
        if (rest > 0) ...[roll(rest), word('min')],
      ];
      words = Fmt.minutes(minutes);
    }
    return Semantics(
      label: words,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: parts,
        ),
      ),
    );
  }
}
