import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../builder/day_disc.dart';
import '../builder/program_math.dart';
import '../builder/rolling.dart';

/// The days of a programme as plates on a steel rail. They roll in one after
/// another and stop where they touch the last one.
class ShelfRail extends StatelessWidget {
  const ShelfRail({super.key, required this.days, this.rolls = 0});

  final List<ProgramDay> days;

  /// Every plate turns once around when this goes up.
  final int rolls;

  static const _gap = 7.0;
  static const _edge = 16.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: [for (final d in days) '${d.name}, ${Fmt.minutes(minutesOf(d))}']
        .join('. '),
    excludeSemantics: true,
    child: LayoutBuilder(
      builder: (context, box) {
        final sizes = [for (final d in days) DayDisc.sizeFor(minutesOf(d))];
        final wanted =
            sizes.fold(0.0, (s, d) => s + d) + _gap * (days.length - 1);
        // A long week gets smaller plates, so it always fits.
        final scale = math.min(1.0, (box.maxWidth - _edge * 2) / wanted);
        var x = _edge;
        final places = <double>[];
        for (final s in sizes) {
          places.add(x);
          x += (s + _gap) * scale;
        }
        final tallest = sizes.fold(DayDisc.least, math.max) * scale;
        return SizedBox(
          height: tallest + 7,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SteelRail(),
              ),
              for (final (i, d) in days.indexed)
                Rolling(
                  key: ValueKey(i),
                  to: places[i],
                  from: box.maxWidth + 10,
                  size: sizes[i] * scale,
                  bottom: 7,
                  delay: Duration(milliseconds: 200 + 90 * i),
                  child: SpringBuilder(
                    to: rolls.toDouble(),
                    mass: Mass.kg25,
                    builder: (context, turn, _) => DayDisc(
                      minutes: minutesOf(d),
                      size: sizes[i] * scale,
                      turn: turn,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}
