import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../plate/split_plate.dart';

/// What this client should eat, and the way to change it.
class PlanCard extends ConsumerWidget {
  const PlanCard({super.key, required this.log});

  final ClientLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    final plan = log.plan;
    final aim = plan.target;
    final edits = ref.watch(canProvider(Permission.editDiets));
    return Section(
      title: 'Meal plan',
      child: KCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SplitPlate(
                  macros: aim,
                  size: 68,
                  child: Icon(
                    Ph.forkKnifeFill,
                    size: 21,
                    color: Plate.white.onFill,
                  ),
                ),
                const H(14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${Fmt.number(aim.kcal.round())} kcal a day',
                        style: KType.heading.size(18).tint(k.ink),
                      ),
                      const V(2),
                      Text(
                        '${aim.protein.round()} g protein, ${aim.carbs.round()} g carbs, ${aim.fat.round()} g fat',
                        style: KType.caption.size(13.5).tint(k.muted),
                      ),
                      const V(2),
                      Text(
                        log.hasPlan
                            ? 'Written on ${Fmt.date(plan.updated)}'
                            : 'Just an estimate so far',
                        style: KType.caption
                            .weight(log.hasPlan ? 480 : 620)
                            .tint(log.hasPlan ? k.muted : k.warn),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (edits) ...[
              const V(14),
              KButton(
                log.hasPlan ? 'Edit meal plan' : 'Write a meal plan',
                kind: log.hasPlan ? KButtonKind.tonal : KButtonKind.filled,
                size: KButtonSize.medium,
                expand: true,
                onPressed: () => context.push('/nutrition/plan/${log.id}'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
