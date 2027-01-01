import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../core/core.dart';

/// The days ahead. The chosen one is a plate that rolls to the next choice, so
/// you can see which way in time you went.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.days,
    required this.value,
    required this.onChanged,
    required this.isOff,
    this.noteOf,
  });

  final List<DateTime> days;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  /// Days without work are written in a quiet colour.
  final bool Function(DateTime day) isOff;

  /// Added to the name of a day for screen readers, such as "3 sessions".
  final String? Function(DateTime day)? noteOf;

  static const _plate = 42.0;
  static const _letters = 18.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final at = days.indexWhere((d) => sameDay(d, value));
    return SizedBox(
      height: _letters + 6 + _plate + 4,
      child: LayoutBuilder(
        builder: (context, box) {
          final slot = box.maxWidth / days.length;
          return Stack(
            children: [
              Row(
                children: [
                  for (final (i, day) in days.indexed)
                    Expanded(child: _day(context, day, chosen: i == at)),
                ],
              ),
              if (at >= 0)
                IgnorePointer(
                  child: ExcludeSemantics(
                    child: SpringBuilder(
                      to: at.toDouble(),
                      mass: Mass.kg15,
                      builder: (context, v, lit) {
                        final x = (v + .5) * slot;
                        return Stack(
                          children: [
                            Positioned(
                              left: x - _plate / 2,
                              top: _letters + 6,
                              child: PlateDisc(
                                plate: k.plate,
                                size: _plate,
                                detail: PlateDetail.simple,
                                turn: x / (math.pi * _plate),
                                child: const SizedBox.shrink(),
                              ),
                            ),
                            // The plate is a lens: dates under it light up as
                            // it passes.
                            ClipPath(
                              clipper: _Lens(
                                Offset(x, _letters + 6 + _plate / 2),
                                _plate / 2,
                              ),
                              child: lit,
                            ),
                          ],
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(top: _letters + 6),
                        child: Row(
                          children: [
                            for (final day in days)
                              Expanded(child: _date(day, k.plate.onFill)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _day(BuildContext context, DateTime day, {required bool chosen}) {
    final k = context.k;
    return Pressable(
      onTap: () => onChanged(day),
      selected: chosen,
      haptic: Haptic.select,
      scale: .9,
      radius: 14,
      label: [Fmt.day(day), Fmt.date(day), ?noteOf?.call(day)].join(', '),
      child: Column(
        children: [
          SizedBox(
            height: _letters,
            child: AnimatedDefaultTextStyle(
              duration: Motion.base,
              style: KType.micro.size(12).tint(chosen ? k.accentInk : k.muted),
              child: Text(
                Fmt.shortWeekday(day),
                textScaler: TextScaler.noScaling,
              ),
            ),
          ),
          const V(6),
          _date(day, isOff(day) ? k.faint : k.ink),
        ],
      ),
    );
  }

  Widget _date(DateTime day, Color color) => SizedBox(
    height: _plate,
    child: Center(
      child: Text(
        '${day.day}',
        textScaler: TextScaler.noScaling,
        style: KType.label.size(16).tint(color),
      ),
    ),
  );
}

class _Lens extends CustomClipper<Path> {
  const _Lens(this.center, this.radius);

  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_Lens old) => old.center != center || old.radius != radius;
}
