import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';

/// Pick an hour from a picture of the day: every bar is as tall as the club is
/// usually busy. Tap one or drag along them.
class HourBars extends StatelessWidget {
  const HourBars({
    super.key,
    required this.hours,
    required this.crowd,
    required this.value,
    required this.onChanged,
    required this.isOpen,
    this.height = 150,
  });

  /// Hours of the day, in order.
  final List<int> hours;

  /// How busy each of [hours] usually is, 0 to 1.
  final List<double> crowd;
  final int value;
  final ValueChanged<int> onChanged;

  /// Whether an hour can still be picked.
  final bool Function(int hour) isOpen;
  final double height;

  static String _name(int hour) => Fmt.time(DateTime(2000, 1, 1, hour));

  void _pick(double x, double width) {
    final i = (x / width * hours.length).floor().clamp(0, hours.length - 1);
    final hour = hours[i];
    if (hour == value || !isOpen(hour)) return;
    Haptics.fire(Haptic.select);
    onChanged(hour);
  }

  void _nudge(int by) {
    var i = hours.indexOf(value) + by;
    while (i >= 0 && i < hours.length) {
      if (isOpen(hours[i])) return onChanged(hours[i]);
      i += by;
    }
  }

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final at = hours.indexOf(value);
    return Semantics(
      slider: true,
      label: 'Time',
      value: _name(value),
      increasedValue: at < hours.length - 1 ? _name(hours[at + 1]) : null,
      decreasedValue: at > 0 ? _name(hours[at - 1]) : null,
      onIncrease: at < hours.length - 1 ? () => _nudge(1) : null,
      onDecrease: at > 0 ? () => _nudge(-1) : null,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / hours.length;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => _pick(d.localPosition.dx, box.maxWidth),
            onHorizontalDragStart: (d) =>
                _pick(d.localPosition.dx, box.maxWidth),
            onHorizontalDragUpdate: (d) =>
                _pick(d.localPosition.dx, box.maxWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, hour) in hours.indexed)
                        Expanded(
                          child: _Bar(
                            share: crowd[i],
                            room: height,
                            inset: slot * .16,
                            color: hour == value
                                ? k.accent
                                : isOpen(hour)
                                ? k.faint.withValues(alpha: .42)
                                : k.sunken,
                          ),
                        ),
                    ],
                  ),
                ),
                const V(Gap.sm),
                SizedBox(
                  height: MediaQuery.textScalerOf(context).scale(18),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (final (i, hour) in hours.indexed)
                        if (i % 4 == 0)
                          Positioned(
                            left: (i + .5) * slot - 30,
                            width: 60,
                            child: Text(
                              _name(hour),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              style: KType.caption.tint(k.muted),
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.share,
    required this.room,
    required this.inset,
    required this.color,
  });

  final double share;
  final double room;
  final double inset;
  final Color color;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    from: 0,
    to: share,
    mass: Mass.kg15,
    builder: (context, v, _) => AnimatedContainer(
      duration: Motion.fast,
      height: (10 + (room - 10) * v).clamp(6, room),
      margin: EdgeInsets.symmetric(horizontal: inset),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(6),
      ),
    ),
  );
}
