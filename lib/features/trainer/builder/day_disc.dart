import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../today/steel.dart';

/// One training day as a plate with its length on it. The longer the day, the
/// bigger the plate.
class DayDisc extends StatelessWidget {
  const DayDisc({
    super.key,
    required this.minutes,
    required this.size,
    this.lit = 1,
    this.turn = 0,
    this.onFloor = false,
  });

  /// Zero for a day without exercises.
  final int minutes;
  final double size;

  /// 1 in the colour of the role, 0 in plain rubber.
  final double lit;

  /// Rotation in turns.
  final double turn;

  /// Colours for the dark floor, or for a card.
  final bool onFloor;

  static const least = 48.0;
  static const most = 68.0;

  /// The plate for a day of this length. An hour and a half is as big as it
  /// gets.
  static double sizeFor(int minutes) =>
      least + (most - least) * math.sqrt(((minutes - 10) / 80).clamp(0, 1));

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final plain = onFloor ? k.floorRaised : k.sunken;
    final quiet = onFloor ? k.onFloorMuted : k.muted;
    final ink = Color.lerp(quiet, k.onAccent, lit.clamp(0, 1))!;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(shape: BoxShape.circle, color: plain),
            child: SizedBox.square(dimension: size),
          ),
          if (lit > 0)
            Opacity(
              opacity: lit.clamp(0, 1),
              child: PlateDisc(
                plate: k.plate,
                size: size,
                detail: PlateDetail.simple,
                turn: turn,
                child: const SizedBox.shrink(),
              ),
            ),
          MediaQuery.withNoTextScaling(
            child: minutes == 0
                ? Icon(Ph.minus, size: 16, color: ink)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      RollingNumber(
                        minutes,
                        style: KType.figure
                            .size(size * .31)
                            .copyWith(height: 1)
                            .tint(ink),
                        mass: Mass.kg5,
                        rollIn: false,
                      ),
                      Text(
                        'min',
                        style: KType.micro
                            .size(11)
                            .copyWith(height: 1.1)
                            .tint(ink),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// A steel rail that plates stand on.
class SteelRail extends StatelessWidget {
  const SteelRail({super.key, this.height = 7});

  final double height;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(double.infinity, height),
    painter: SteelPainter(axis: Axis.horizontal, thickness: height),
  );
}
