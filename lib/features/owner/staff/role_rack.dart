import 'package:material_ui/material_ui.dart';

import '../../../app/role_style.dart';
import '../../../core/core.dart';
import '../../../data/data.dart';
import '../people/drift_rail.dart';

/// Roles someone on the team can have, the lightest plate first.
const teamRoles = [
  Role.reception,
  Role.trainer,
  Role.nutritionist,
  Role.technician,
  Role.owner,
];

/// The plates of the team standing on a rail. Tap one to take it.
///
/// The taken plate leaves a ring where it stood, unless [stays] is set.
class RoleRack extends StatelessWidget {
  const RoleRack({
    super.key,
    required this.value,
    required this.onTap,
    this.onFloor = false,
    this.stays = true,
    this.keys = const {},
  });

  final Role? value;
  final ValueChanged<Role> onTap;
  final bool onFloor;

  /// Keeps the taken plate on the rack, lifted a little.
  final bool stays;

  /// To find out where a plate stands.
  final Map<Role, GlobalKey> keys;

  /// Size of a plate on a rack of this width.
  static double plateFor(double width) =>
      (width / teamRoles.length - 10).clamp(40.0, 60.0);

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return LayoutBuilder(
      builder: (context, box) {
        final size = plateFor(box.maxWidth);
        return Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: size + 10,
              height: 7,
              child: const SteelRail(),
            ),
            Row(
              children: [
                for (final role in teamRoles)
                  Expanded(
                    child: Pressable(
                      onTap: () => onTap(role),
                      selected: role == value,
                      haptic: Haptic.medium,
                      scale: .93,
                      radius: 16,
                      label: role.label,
                      child: Column(
                        children: [
                          SizedBox(
                            height: size + 10,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: SizedBox.square(
                                key: keys[role],
                                dimension: size,
                                child: _Plate(
                                  role: role,
                                  size: size,
                                  taken: role == value,
                                  stays: stays,
                                  ring: onFloor ? k.onFloorMuted : k.faint,
                                ),
                              ),
                            ),
                          ),
                          const V(15),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                role.label,
                                maxLines: 1,
                                style: KType.caption
                                    .size(12.5)
                                    .weight(role == value ? 680 : 520)
                                    .tint(
                                      role == value
                                          ? (onFloor ? k.onFloor : k.ink)
                                          : (onFloor
                                                ? k.onFloorMuted
                                                : k.muted),
                                    ),
                              ),
                            ),
                          ),
                        ],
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

class _Plate extends StatelessWidget {
  const _Plate({
    required this.role,
    required this.size,
    required this.taken,
    required this.stays,
    required this.ring,
  });

  final Role role;
  final double size;
  final bool taken;
  final bool stays;
  final Color ring;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: taken ? 1 : 0,
    mass: Mass.kg5,
    builder: (context, v, plate) {
      if (stays) {
        return Transform.translate(offset: Offset(0, -10 * v), child: plate);
      }
      final gone = v.clamp(0.0, 1.0);
      return Stack(
        fit: StackFit.expand,
        children: [
          Opacity(
            opacity: gone * .5,
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ring, width: 1.5),
                ),
              ),
            ),
          ),
          // Gone at once when it is taken, and back with a little weight.
          Transform.scale(scale: taken ? 0 : 1 - gone * .6, child: plate),
        ],
      );
    },
    child: PlateDisc(
      plate: role.plate,
      size: size,
      detail: PlateDetail.simple,
      child: Icon(role.icon, size: size * .42, color: role.plate.onFill),
    ),
  );
}
