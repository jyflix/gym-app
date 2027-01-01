import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../plate/split_plate.dart';
import 'food_facts.dart';

/// One food: what it is made of as a tiny plate, and how much protein its
/// energy brings.
class FoodRow extends StatelessWidget {
  const FoodRow({super.key, required this.food, required this.onTap});

  final Food food;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final per = proteinPer100(food);
    return Pressable(
      onTap: onTap,
      scale: .985,
      radius: 18,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            SplitPlate(
              macros: food.macros,
              size: 54,
              child: Icon(
                foodPicture(food),
                size: 19,
                color: Plate.white.onFill,
              ),
            ),
            const H(14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.strong.size(16).tint(k.ink),
                  ),
                  const V(2),
                  Text(
                    '${food.serving}, ${Fmt.number(food.macros.kcal.round())} kcal',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
            const H(Gap.md),
            Semantics(
              label: '${Fmt.plain(per)} grams of protein in 100 kilocalories',
              excludeSemantics: true,
              child: Text(
                '${Fmt.plain(per)} g',
                style: KType.heading.tabular.tint(k.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
