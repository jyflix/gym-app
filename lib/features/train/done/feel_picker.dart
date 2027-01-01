import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';

/// How a workout felt, as five plates from light to heavy on one rail.
class FeelPicker extends StatelessWidget {
  const FeelPicker({super.key, required this.value, required this.onChanged});

  /// 1 to 5, or null while nothing is picked.
  final int? value;
  final ValueChanged<int> onChanged;

  /// The history uses the same ones.
  static const words = ['Rough', 'Heavy', 'Okay', 'Good', 'Great'];

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 1; i <= 5; i++)
              Expanded(
                child: Pressable(
                  onTap: () => onChanged(i),
                  selected: value == i,
                  haptic: Haptic.medium,
                  scale: .9,
                  label: words[i - 1],
                  child: SizedBox(
                    height: 66,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: _FeelPlate(size: 34.0 + i * 5, on: value == i),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Container(
          height: 5,
          decoration: BoxDecoration(
            color: k.onFloorMuted.withValues(alpha: .55),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const V(8),
        ExcludeSemantics(
          child: Row(
            children: [
              for (final (i, word) in words.indexed)
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.fast,
                    textAlign: TextAlign.center,
                    style: KType.caption
                        .weight(value == i + 1 ? 680 : 480)
                        .tint(value == i + 1 ? k.onFloor : k.onFloorMuted),
                    child: Text(word, maxLines: 1, softWrap: false),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bare steel until it is picked. Then it takes the role's colour and hops.
class _FeelPlate extends StatelessWidget {
  const _FeelPlate({required this.size, required this.on});

  final double size;
  final bool on;

  @override
  Widget build(BuildContext context) => SpringBuilder(
    to: on ? 1 : 0,
    mass: Mass.kg15,
    builder: (context, v, _) => Transform.scale(
      scale: 1 + .16 * v,
      alignment: Alignment.bottomCenter,
      child: Opacity(
        opacity: .8 + .2 * v.clamp(0, 1),
        child: PlateDisc(
          plate: on ? context.k.plate : Plate.steel,
          size: size,
          turn: v * .5,
          detail: PlateDetail.simple,
          child: on
              ? Icon(Ph.check, size: size * .42, color: context.k.plate.onFill)
              : const SizedBox.shrink(),
        ),
      ),
    ),
  );
}
