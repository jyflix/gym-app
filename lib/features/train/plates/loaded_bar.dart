import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import 'bar_load.dart';

/// The bar with exactly the plates for a weight, and those plates in words.
class LoadedBar extends StatelessWidget {
  const LoadedBar({
    super.key,
    required this.load,
    required this.height,
    this.onFloor = true,
  });

  final BarLoad load;

  /// Height of the biggest plate.
  final double height;

  /// Colours for the dark floor, or for a sheet.
  final bool onFloor;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final (plates, place) = load.isEmpty
        ? ('${Fmt.plain(load.bar)} kg', 'just the bar')
        : (load.sum, 'each side');
    return LayoutBuilder(
      builder: (context, box) => Stack(
        alignment: Alignment.center,
        children: [
          Barbell(
            perSide: load.perSide,
            height: height,
            delay: const Duration(milliseconds: 380),
          ),
          // Hangs from the middle of the bar, where there is never a plate.
          Positioned(
            top: height * .58,
            width: box.maxWidth * .37,
            height: height * .42,
            child: AnimatedSwitcher(
              duration: Motion.fast,
              child: FittedBox(
                key: ValueKey(plates),
                fit: BoxFit.scaleDown,
                alignment: Alignment.topCenter,
                child: Column(
                  children: [
                    Text(
                      plates,
                      style: KType.heading.tint(onFloor ? k.onFloor : k.ink),
                    ),
                    Text(
                      place,
                      style: KType.caption.tint(
                        onFloor ? k.onFloorMuted : k.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
