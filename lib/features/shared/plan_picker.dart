import 'package:material_ui/material_ui.dart';

import '../../core/core.dart';
import '../../domain/domain.dart';

/// A short list of plans to choose from, for renewals and the front desk. New
/// users get a richer screen of their own.
class PlanPicker extends StatelessWidget {
  const PlanPicker({
    super.key,
    required this.plans,
    required this.value,
    required this.onChanged,
    this.current,
  });

  final List<Plan> plans;

  /// Id of the chosen plan.
  final String? value;
  final ValueChanged<Plan> onChanged;

  /// Id of the plan the person has now. Gets a label.
  final String? current;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Gap.sm,
    children: [
      for (final p in plans)
        if (p.active || p.id == current)
          _PlanTile(
            plan: p,
            selected: p.id == value,
            current: p.id == current,
            onTap: () => onChanged(p),
          ),
    ],
  );
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.plan,
    required this.selected,
    required this.current,
    required this.onTap,
  });

  final Plan plan;
  final bool selected;
  final bool current;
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(plan.name, style: KType.heading.tint(k.ink)),
                      if (current)
                        const StatusTag('Current')
                      else if (plan.popular)
                        const StatusTag('Most picked', tone: Tone.accent),
                    ],
                  ),
                  const V(2),
                  Text(plan.tagline, style: KType.caption.tint(k.muted)),
                ],
              ),
            ),
            const H(12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(Fmt.money(plan.price), style: KType.heading.tint(k.ink)),
                Text(
                  plan.months == 1
                      ? 'a month'
                      : '${Fmt.money(plan.perMonth)} a month',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
