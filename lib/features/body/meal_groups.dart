import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'food_words.dart';
import 'fuel_hero.dart';
import 'fuel_sheets.dart';

/// Breakfast, lunch, snacks and dinner of one day, with what was eaten.
class MealGroups extends ConsumerStatefulWidget {
  const MealGroups({super.key, required this.memberId, required this.day});

  final String memberId;
  final DateTime day;

  @override
  ConsumerState<MealGroups> createState() => _MealGroupsState();
}

class _MealGroupsState extends ConsumerState<MealGroups> {
  /// Rows that were here before. New ones open up, so you see what was added.
  Set<String>? _known;

  static String _mark(MealEntry m) =>
      '${m.foodId} ${m.at.millisecondsSinceEpoch}';

  @override
  void didUpdateWidget(MealGroups old) {
    super.didUpdateWidget(old);
    if (!sameDay(old.day, widget.day)) _known = null;
  }

  void _remove(MealEntry m) {
    final store = ref.read(gymProvider.notifier);
    attempt(
      context,
      () => store.removeMeal(m.id),
      done: 'Removed ${foodById(m.foodId).name}',
      action: 'Undo',
      onAction: () {
        _known?.remove(_mark(m));
        store.logMeal(m.foodId, m.slot, qty: m.qty, at: m.at);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(gymProvider.select((g) => g.meals));
    final plan = watchDiet(ref, widget.memberId).meals;
    final gym = ref.read(gymProvider);
    final today = sameDay(widget.day, now());
    final meals = gym.mealsOn(widget.memberId, widget.day)
      ..sort((a, b) {
        final at = a.at.compareTo(b.at);
        return at != 0 ? at : a.foodId.compareTo(b.foodId);
      });
    final next = today ? gym.nextMeal(widget.memberId, now()) : null;
    final known = _known ??= {for (final m in meals) _mark(m)};
    final fresh = {
      for (final m in meals)
        if (!known.contains(_mark(m))) _mark(m),
    };
    known.addAll(fresh);

    return Section(
      title: 'Meals',
      child: Column(
        spacing: 10,
        children: [
          for (final slot in MealSlot.values)
            _Meal(
              slot: slot,
              entries: [
                for (final m in meals)
                  if (m.slot == slot) m,
              ],
              idea: plan.where((p) => p.slot == slot).firstOrNull,
              state: slot == next
                  ? _Empty.next
                  : today
                  ? _Empty.open
                  : _Empty.missed,
              isFresh: (m) => fresh.contains(_mark(m)),
              onAdd: () => context.push(foodRoute(slot, widget.day)),
              onEdit: (m) => editMeal(context, ref, m),
              onRemove: _remove,
            ),
        ],
      ),
    );
  }
}

/// Why a meal is empty.
enum _Empty { next, open, missed }

class _Meal extends StatelessWidget {
  const _Meal({
    required this.slot,
    required this.entries,
    required this.idea,
    required this.state,
    required this.isFresh,
    required this.onAdd,
    required this.onEdit,
    required this.onRemove,
  });

  final MealSlot slot;
  final List<MealEntry> entries;
  final PlannedMeal? idea;
  final _Empty state;
  final bool Function(MealEntry m) isFresh;
  final VoidCallback onAdd;
  final ValueChanged<MealEntry> onEdit;
  final ValueChanged<MealEntry> onRemove;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final kcal = entries.fold(
      0.0,
      (s, m) => s + foodById(m.foodId).macros.kcal * m.qty,
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(Corner.card),
      child: ColoredBox(
        color: k.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 7, 7, 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(slot.label, style: KType.heading.tint(k.ink)),
                  ),
                  const H(Gap.sm),
                  if (entries.isNotEmpty)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        RollingNumber(
                          kcal.round(),
                          format: Fmt.number,
                          rollIn: false,
                          style: KType.label.tabular.tint(k.ink),
                        ),
                        Text(' kcal', style: KType.caption.tint(k.muted)),
                      ],
                    )
                  else
                    Text(
                      switch (state) {
                        _Empty.next => 'Up next',
                        _Empty.open => 'Nothing yet',
                        _Empty.missed => 'Nothing logged',
                      },
                      style: KType.caption.tint(
                        state == _Empty.next ? k.accentInk : k.muted,
                      ),
                    ),
                  const H(Gap.md),
                  KIconButton(
                    Ph.plus,
                    label: 'Add to ${slot.word}',
                    size: 44,
                    iconSize: 17,
                    onPressed: onAdd,
                  ),
                ],
              ),
            ),
            if (idea case final plan?
                when entries.isEmpty && state == _Empty.open)
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.xl, 15),
                child: Text(
                  'Plan: ${plan.title}. ${plan.detail}',
                  style: KType.caption.size(13.5).tint(k.muted),
                ),
              ),
            for (final m in entries)
              SwipeAway(
                key: ValueKey(m.id),
                label: 'Remove',
                deletes: true,
                arrives: isFresh(m),
                onGone: () => onRemove(m),
                child: _Eaten(entry: m, onTap: () => onEdit(m)),
              ),
            if (entries.isNotEmpty) const V(6),
          ],
        ),
      ),
    );
  }
}

class _Eaten extends StatelessWidget {
  const _Eaten({required this.entry, required this.onTap});

  final MealEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    final food = foodById(entry.foodId);
    return Pressable(
      onTap: onTap,
      scale: .985,
      hint: 'Changes the amount',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 46),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 5),
          child: Row(
            children: [
              Icon(foodIcon(food), size: 21, color: k.accentInk),
              const H(Gap.md),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: food.name,
                    style: KType.body.size(15).weight(520).tint(k.ink),
                    children: [
                      TextSpan(
                        text: '  ${amountText(food, entry.qty)}',
                        style: KType.caption.tint(k.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const H(Gap.md),
              Text(
                Fmt.number((food.macros.kcal * entry.qty).round()),
                style: KType.caption.size(13.5).tabular.tint(k.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
