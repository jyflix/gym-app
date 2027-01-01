import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// The days of a programme as plates on a rail, each with its name.
class DayPlates extends StatelessWidget {
  const DayPlates({
    super.key,
    required this.days,
    required this.lit,
    this.next,
    this.onFloor = false,
    this.centred = false,
    this.rolls = 0,
    this.onTap,
  });

  final List<ProgramDay> days;

  /// Whether the plate of a day shows its colour.
  final bool Function(int day) lit;

  /// Gets a ring: the day that is up next.
  final int? next;
  final bool onFloor;

  /// Spreads the plates around the middle instead of starting at the left.
  final bool centred;

  /// Every plate rolls once around when this goes up.
  final int rolls;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / days.length;
        final size = math.min(40.0, slot - 6);
        final first = centred ? slot / 2 : size / 2;
        return Stack(
          children: [
            Positioned(
              left: first,
              right: slot - first,
              top: size / 2 - 1.25,
              height: 2.5,
              child: ColoredBox(color: onFloor ? k.floorRaised : k.sunken),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (i, day) in days.indexed)
                  SizedBox(
                    width: slot,
                    child: _Slot(
                      label: day.name,
                      bright: onFloor && (i == next || onTap != null && lit(i)),
                      onFloor: onFloor,
                      centred: centred,
                      onTap: onTap == null ? null : () => onTap!(i),
                      selected: lit(i),
                      plate: SpringBuilder(
                        to: rolls.toDouble(),
                        mass: Mass.kg25,
                        builder: (context, turn, _) => _DayPlate(
                          number: i + 1,
                          lit: lit(i),
                          ring: i == next,
                          size: size,
                          onFloor: onFloor,
                          turn: turn,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// A plate with its name below, which can be a button.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.label,
    required this.bright,
    required this.onFloor,
    required this.centred,
    required this.onTap,
    required this.selected,
    required this.plate,
  });

  final String label;
  final bool bright;
  final bool onFloor;
  final bool centred;
  final VoidCallback? onTap;
  final bool selected;
  final Widget plate;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final quiet = onFloor ? k.onFloorMuted : k.muted;
    final body = Column(
      crossAxisAlignment: centred
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        plate,
        const V(7),
        Padding(
          padding: centred
              ? const EdgeInsets.symmetric(horizontal: 4)
              : const EdgeInsets.only(right: 8),
          child: AnimatedDefaultTextStyle(
            duration: Motion.base,
            style: KType.micro.size(12).tint(bright ? k.onFloor : quiet),
            child: Text(
              label,
              textAlign: centred ? TextAlign.center : TextAlign.start,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
    if (onTap == null) return body;
    return Pressable(
      onTap: onTap,
      selected: selected,
      label: label,
      hint: 'Shows only this day',
      haptic: Haptic.medium,
      scale: .94,
      radius: 14,
      child: body,
    );
  }
}

/// One numbered plate. It rolls half a turn into its seat when it lights up.
class _DayPlate extends StatelessWidget {
  const _DayPlate({
    required this.number,
    required this.lit,
    required this.ring,
    required this.size,
    required this.onFloor,
    required this.turn,
  });

  final int number;
  final bool lit;
  final bool ring;
  final double size;
  final bool onFloor;

  /// Extra turns.
  final double turn;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return SpringBuilder(
      to: lit ? 1 : 0,
      mass: Mass.kg15,
      builder: (context, v, _) {
        final on = v.clamp(0.0, 1.0);
        return SizedBox.square(
          dimension: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: onFloor ? k.floorRaised : k.sunken,
                  border: ring
                      ? Border.all(
                          color: onFloor ? k.floorAccent : k.accentInk,
                          width: 2,
                        )
                      : null,
                ),
                child: SizedBox.square(dimension: size),
              ),
              if (on > 0)
                Transform.scale(
                  scale: .6 + .4 * v,
                  child: Opacity(
                    opacity: on,
                    child: PlateDisc(
                      plate: k.plate,
                      size: size,
                      detail: PlateDetail.simple,
                      turn: turn + .5 * v,
                      child: const SizedBox.shrink(),
                    ),
                  ),
                ),
              Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: KType.heading
                    .size(size * .4)
                    .tint(
                      Color.lerp(
                        onFloor ? k.onFloorMuted : k.muted,
                        k.plate.onFill,
                        on,
                      )!,
                    ),
              ),
            ],
          ),
        );
      },
    );
  }
}
