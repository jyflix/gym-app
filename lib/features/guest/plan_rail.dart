import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../data/data.dart';
import '../shared/club_plate.dart';

/// Hero tag of the plate that travels from the plans to the checkout.
const planPlateTag = 'plan-plate';

/// A plan as a plate. The longer it runs, the bigger the plate.
class PlanPlate extends StatelessWidget {
  const PlanPlate({
    super.key,
    required this.plan,
    required this.size,
    this.plate = Plate.white,
    this.turn = 0,
  });

  final Plan plan;
  final double size;
  final Plate plate;
  final double turn;

  /// Share of the biggest plate: a year is full size, a month a little over
  /// half.
  static double shareOf(Plan plan) =>
      .56 + .44 * math.sqrt(((plan.months - 1) / 11).clamp(0, 1));

  @override
  Widget build(BuildContext context) => ClubPlate(
    plate: plate,
    size: size,
    bottom: Fmt.count(plan.months, 'MONTH', 'MONTHS'),
    turn: turn,
  );
}

/// Plans standing on a steel rail. Swipe and they roll past.
class PlanRail extends StatelessWidget {
  const PlanRail({
    super.key,
    required this.controller,
    required this.plans,
    required this.current,
    required this.onChanged,
    required this.onTap,
    this.height = 200,
  });

  final PageController controller;
  final List<Plan> plans;
  final int current;
  final ValueChanged<int> onChanged;

  /// Called for the plate in front. Others roll to the front when tapped.
  final VoidCallback onTap;
  final double height;

  static const _rail = 8.0;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth * controller.viewportFraction;
        final biggest = height - _rail;
        return Stack(
          children: [
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: _rail,
              child: SteelRail(),
            ),
            Positioned.fill(
              bottom: _rail,
              child: PageView.builder(
                controller: controller,
                itemCount: plans.length,
                onPageChanged: onChanged,
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: controller,
                  builder: (context, _) {
                    final page = controller.position.haveDimensions
                        ? controller.page ?? current.toDouble()
                        : current.toDouble();
                    final off = i - page;
                    final near = (1 - off.abs()).clamp(0.0, 1.0);
                    final plan = plans[i];
                    final size = biggest * PlanPlate.shareOf(plan);
                    final disc = PlanPlate(
                      plan: plan,
                      size: size,
                      // Rolls exactly as far as it travels.
                      turn: off * slot / (math.pi * size),
                    );
                    return Semantics(
                      button: true,
                      selected: i == current,
                      label:
                          '${plan.name}, ${Fmt.money(plan.perMonth)} a month',
                      excludeSemantics: true,
                      child: GestureDetector(
                        // Little of the next plate shows, so the room around
                        // it counts as well.
                        behavior: i == current
                            ? HitTestBehavior.deferToChild
                            : HitTestBehavior.opaque,
                        onTap: () => i == current
                            ? onTap()
                            : controller.animateToPage(
                                i,
                                duration: const Duration(milliseconds: 560),
                                curve: const Cubic(.3, 1, .4, 1),
                              ),
                        child: Opacity(
                          opacity: .3 + .7 * near,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: i == current
                                ? Hero(tag: planPlateTag, child: disc)
                                : disc,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// The steel the plates stand on.
class SteelRail extends StatelessWidget {
  const SteelRail({super.key});

  @override
  Widget build(BuildContext context) {
    final steel = Plate.steel.fill;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(steel, Colors.white, .7)!,
            steel,
            Color.lerp(steel, Colors.black, .45)!,
          ],
        ),
      ),
    );
  }
}
