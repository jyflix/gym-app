import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// A plate with the name of the club cast into it.
class ClubPlate extends ConsumerWidget {
  const ClubPlate({
    super.key,
    required this.size,
    required this.bottom,
    this.plate = Plate.white,
    this.turn = 0,
    this.child,
  });

  final double size;
  final String bottom;
  final Plate plate;
  final double turn;
  final Widget? child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PlateDisc(
    plate: plate,
    size: size,
    top: ref.watch(gymProvider.select((g) => g.info.name)).toUpperCase(),
    bottom: bottom,
    turn: turn,
    child: child,
  );
}
