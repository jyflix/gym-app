import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';
import '../log/client_log.dart';
import '../log/words.dart';

/// What was on the plate, meal by meal, and how much water went with it.
class MealsOfDay extends ConsumerStatefulWidget {
  const MealsOfDay({super.key, required this.log, required this.daysAgo});

  final ClientLog log;
  final int daysAgo;

  @override
  ConsumerState<MealsOfDay> createState() => _MealsOfDayState();
}

class _MealsOfDayState extends ConsumerState<MealsOfDay> {
  /// Which side the day comes in from: earlier days live on the left.
  double _side = 0;

  @override
  void didUpdateWidget(MealsOfDay old) {
    super.didUpdateWidget(old);
    if (old.daysAgo != widget.daysAgo) {
      _side = widget.daysAgo > old.daysAgo ? -1 : 1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final t = log.today;
    final day = DateTime(t.year, t.month, t.day - widget.daysAgo);
    ref.watch(gymProvider.select((g) => g.meals));
    final water = ref.watch(gymProvider.select((g) => g.waterOn(log.id, day)));
    final meals = ref.read(gymProvider).mealsOn(log.id, day);
    final latest = meals.fold(
      -1,
      (i, m) => m.slot.index > i ? m.slot.index : i,
    );
    return Section(
      title: 'What ${log.who.firstName} ate',
      child: AnimatedSize(
        duration: Motion.base,
        curve: Motion.move,
        alignment: Alignment.topCenter,
        child: Reveal(
          key: ValueKey(widget.daysAgo),
          from: Offset(36 * _side, 0),
          scale: 1,
          child: KGroup(
            children: [
              if (meals.isEmpty)
                const KRow(
                  title: 'No meals written down',
                  leading: IconWell(Ph.forkKnifeFill),
                )
              else
                for (final slot in MealSlot.values)
                  _Meal(
                    slot: slot,
                    entries: [
                      for (final m in meals)
                        if (m.slot == slot) m,
                    ],
                    // Later meals of today are not missing, just not eaten yet.
                    ahead: widget.daysAgo == 0 && slot.index > latest,
                  ),
              _Water(ml: water, goal: log.plan.waterMl),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meal extends StatelessWidget {
  const _Meal({required this.slot, required this.entries, required this.ahead});

  final MealSlot slot;
  final List<MealEntry> entries;
  final bool ahead;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final empty = entries.isEmpty;
    final sum = entries.fold(
      const Macros(),
      (s, m) => s + foodById(m.foodId).macros * m.qty,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 13, Gap.lg, 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  slot.label,
                  style: KType.strong.tint(empty ? k.muted : k.ink),
                ),
                if (!empty) ...[
                  const V(2),
                  Text(
                    menu(entries),
                    style: KType.caption.size(13.5).tint(k.muted),
                  ),
                ],
              ],
            ),
          ),
          const H(Gap.lg),
          if (empty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                ahead ? 'Not yet' : 'Nothing logged',
                style: KType.caption.tint(k.muted),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${Fmt.number(sum.kcal.round())} kcal',
                  style: KType.label.tabular.tint(k.ink),
                ),
                const V(3),
                Text(
                  '${sum.protein.round()} g protein',
                  style: KType.caption.tint(k.muted),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Water extends StatelessWidget {
  const _Water({required this.ml, required this.goal});

  final int ml;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 13, Gap.lg, 16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text('Water', style: KType.strong.tint(k.ink))),
              const H(Gap.md),
              Text(
                '${Fmt.plain(ml / 1000, 2)} of ${Fmt.plain(goal / 1000, 2)} litres',
                style: KType.label.tabular.tint(k.ink),
              ),
            ],
          ),
          const V(10),
          SpringBuilder(
            from: 0,
            to: goal == 0 ? 0 : (ml / goal).clamp(0, 1),
            mass: Mass.kg25,
            delay: const Duration(milliseconds: 200),
            builder: (context, v, _) => Container(
              height: 6,
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: k.sunken,
                borderRadius: BorderRadius.circular(3),
              ),
              child: FractionallySizedBox(
                widthFactor: v.clamp(0, 1),
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: k.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
