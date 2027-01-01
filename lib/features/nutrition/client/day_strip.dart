import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../log/client_log.dart';
import '../log/day_dots.dart';
import 'day_words.dart';

/// The last seven days and today, on the floor. Each has its tiny plate, the
/// chosen one stands on a tray that slides along.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.log,
    required this.daysAgo,
    required this.onChanged,
  });

  final ClientLog log;

  /// The chosen day. Today is 0.
  final int daysAgo;
  final ValueChanged<int> onChanged;

  static const days = logDays + 1;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth / days;
        return Stack(
          children: [
            SpringBuilder(
              to: (days - 1 - daysAgo).toDouble(),
              mass: Mass.kg5,
              builder: (context, v, tray) => Positioned(
                left: v * w + 2,
                width: w - 4,
                top: 0,
                bottom: 0,
                child: tray!,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: k.floorRaised,
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
            ),
            Row(
              children: [
                for (var ago = days - 1; ago >= 0; ago--)
                  Expanded(child: _day(context, ago)),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _day(BuildContext context, int ago) {
    final k = context.k;
    final t = log.today;
    final day = DateTime(t.year, t.month, t.day - ago);
    final eaten = log.daysAgo(ago);
    final on = ago == daysAgo;
    return Pressable(
      onTap: () => onChanged(ago),
      selected: on,
      haptic: Haptic.select,
      scale: .9,
      radius: 15,
      label: [
        ago < 2 ? Fmt.day(day) : dayName(day),
        if (eaten == null) 'nothing logged',
      ].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Column(
          children: [
            AnimatedDefaultTextStyle(
              duration: Motion.base,
              style: KType.label.tint(on ? k.onFloor : k.onFloorMuted),
              child: Text(
                Fmt.shortWeekday(day).substring(0, 1),
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.3),
              ),
            ),
            const V(6),
            DayDot(
              eaten == null ? null : closenessOf(eaten, log.target),
              size: 14,
              onFloor: true,
              delay: Duration(milliseconds: 260 + 45 * (days - ago)),
            ),
          ],
        ),
      ),
    );
  }
}
