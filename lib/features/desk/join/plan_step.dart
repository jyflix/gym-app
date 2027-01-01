import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../../shared/plan_picker.dart';
import '../member/promo_chips.dart';

/// What a day pass costs.
const dayPassPrice = 399;

/// A plan, or a pass for today.
class PlanStep extends ConsumerWidget {
  const PlanStep({
    super.key,
    required this.planId,
    required this.code,
    required this.dayPass,
    required this.onPlan,
    required this.onDayPass,
    required this.onCode,
  });

  /// The chosen plan, or null for a day pass.
  final String? planId;
  final String? code;

  /// Whether a day pass is on offer.
  final bool dayPass;
  final ValueChanged<Plan> onPlan;
  final VoidCallback onDayPass;
  final ValueChanged<String?> onCode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(gymProvider.select((g) => g.plans));
    final promos = ref.watch(gymProvider.select((g) => g.promos));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlanPicker(plans: plans, value: planId, onChanged: onPlan),
        if (dayPass) ...[
          const V(Gap.sm),
          _DayPass(selected: planId == null, onTap: onDayPass),
        ],
        AnimatedSize(
          duration: Motion.base,
          curve: Motion.move,
          alignment: Alignment.topCenter,
          child: planId == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: Gap.xl),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: PromoChips(
                      promos: promos,
                      value: code,
                      onChanged: onCode,
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _DayPass extends StatelessWidget {
  const _DayPass({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Pressable(
      onTap: onTap,
      selected: selected,
      haptic: Haptic.select,
      scale: .98,
      radius: Corner.card,
      child: AnimatedContainer(
        duration: Motion.base,
        padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
        decoration: BoxDecoration(
          color: selected ? k.accentSoft : k.surface,
          borderRadius: BorderRadius.circular(Corner.card),
          border: Border.all(
            width: 2,
            color: selected ? k.accentInk : Colors.transparent,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Day pass', style: KType.heading.tint(k.ink)),
                  const V(2),
                  Text(
                    'In and out until midnight',
                    style: KType.caption.tint(k.muted),
                  ),
                ],
              ),
            ),
            const H(12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(Fmt.money(dayPassPrice), style: KType.heading.tint(k.ink)),
                Text('once', style: KType.caption.tint(k.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
