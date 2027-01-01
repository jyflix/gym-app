import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import 'dinner_plate.dart';
import 'food_drop.dart';
import 'food_words.dart';

/// The bar at the bottom while adding food: the day's plate with this meal on
/// it, what the meal adds up to, and the way out.
class FoodTray extends StatelessWidget {
  const FoodTray({
    super.key,
    required this.plateKey,
    required this.meal,
    required this.shares,
    required this.hits,
    required this.onDone,
  });

  /// Where falling food should land.
  final GlobalKey plateKey;

  /// What is on the plate, in the order it got there.
  final List<MealEntry> meal;

  /// How full the day's plate is with this meal.
  final RimShares shares;

  /// Goes up each time something lands.
  final int hits;
  final VoidCallback onDone;

  static const _plate = 92.0;

  /// Height a screen should keep free for the tray, without the safe area.
  static const room = 68.0;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final media = MediaQuery.of(context);
    final sum = meal.fold(
      const Macros(),
      (s, m) => s + foodById(m.foodId).macros * m.qty,
    );
    return Padding(
      padding:
          KScreen.pagePadding(context)
              .copyWith(bottom: math.max(media.padding.bottom, 12) + 2) -
          const EdgeInsets.symmetric(horizontal: 6),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomLeft,
        children: [
          RubberFloor(
            color: k.isDark ? k.raised : k.floor,
            radius: BorderRadius.circular(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(_plate + 20, 10, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                RollingNumber(
                                  sum.kcal.round(),
                                  format: Fmt.number,
                                  rollIn: false,
                                  style: KType.figure.size(24).tint(k.onFloor),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(
                                    left: 4,
                                    bottom: 2,
                                  ),
                                  child: Text(
                                    'kcal',
                                    style: KType.caption.tint(k.onFloorMuted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const V(1),
                          Text(
                            meal.isEmpty
                                ? 'Nothing on it yet'
                                : '${sum.protein.round()} g protein',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: KType.caption.tint(k.onFloorMuted),
                          ),
                        ],
                      ),
                    ),
                    const H(Gap.sm),
                    KButton(
                      'Done',
                      kind: KButtonKind.floor,
                      size: KButtonSize.medium,
                      onPressed: onDone,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            bottom: 8,
            child: Thud(
              hits: hits,
              child: DinnerPlate(
                key: plateKey,
                shares: shares,
                size: _plate,
                growIn: false,
                carried: true,
                child: _Helping(foods: [for (final m in meal) m.foodId]),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small pictures of what is on the plate. Each one bounces as it lands.
class _Helping extends StatelessWidget {
  const _Helping({required this.foods});

  final List<String> foods;

  static const _most = 6;

  @override
  Widget build(BuildContext context) {
    final shown = foods.toSet().toList();
    final list = shown.skip(math.max(0, shown.length - _most)).toList();
    final n = list.length;
    final (ring, size) = switch (n) {
      0 || 1 => (0.0, 26.0),
      2 => (12.5, 20.0),
      3 => (14.5, 18.0),
      4 => (16.0, 17.0),
      _ => (18.0, 15.0),
    };
    return SizedBox.square(
      dimension: 64,
      child: Stack(
        children: [
          for (final (i, id) in list.indexed)
            AnimatedAlign(
              key: ValueKey(id),
              duration: Motion.slow,
              curve: Curves.easeOutBack,
              alignment: () {
                final at = Offset.fromDirection(
                  (n == 2 ? math.pi : -math.pi / 2) + i * 2 * math.pi / n,
                  ring,
                );
                final room = (64 - size) / 2;
                return Alignment(at.dx / room, at.dy / room);
              }(),
              child: SpringBuilder(
                from: .2,
                to: 1,
                mass: Mass.kg5,
                builder: (context, v, child) =>
                    Transform.scale(scale: v, child: child),
                child: Icon(
                  foodIcon(foodById(id)),
                  size: size,
                  color: Plate.white.onFill,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
