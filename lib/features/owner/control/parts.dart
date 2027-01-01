import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

export '../../shared/effect.dart';

/// Shows [child] while the owner may do [permission]. Owners can switch things
/// off for themselves, so what is missing says where to get it back.
class OwnerMay extends ConsumerWidget {
  const OwnerMay(this.permission, {super.key, required this.child});

  final Permission permission;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(canProvider(permission))) return child;
    return EmptyState(
      title: 'Switched off for owners',
      body:
          '"${permission.label}" is off for your role. You can switch it on again yourself.',
      picture: const IconWell(Ph.lockKeyFill, size: 72),
      action: 'Who can do what',
      onAction: () => context.push('/owner/access'),
    );
  }
}

/// The steel that plates stand on, lit from above.
class SteelRail extends StatelessWidget {
  const SteelRail({super.key, this.height = 8});

  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: steelShades,
        ),
      ),
    ),
  );
}

/// Steel from its bright edge to its shadow.
final List<Color> steelShades = [
  Color.lerp(Plate.steel.fill, Colors.white, .68) ?? Plate.steel.fill,
  Plate.steel.fill,
  Color.lerp(Plate.steel.fill, Colors.black, .42) ?? Plate.steel.fill,
];
