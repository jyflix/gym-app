import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/actions.dart';
import '../../core/charts/charts.dart';
import '../../core/core.dart';
import '../../data/data.dart';
import 'food_words.dart';

/// Changes how much of something was eaten, in place. Nothing left takes it off
/// the day.
void changeAmount(GymStore store, MealEntry entry, double qty) {
  store.removeMeal(entry.id);
  if (qty > 0) {
    store.logMeal(entry.foodId, entry.slot, qty: qty, at: entry.at);
  }
}

/// The numbers behind a day's plate, and who set the targets.
Future<void> showTargets(
  BuildContext context, {
  required String memberId,
  required DateTime day,
}) => showKSheet<void>(
  context,
  title: sameDay(day, now()) ? 'Today\'s targets' : Fmt.day(day),
  builder: (context) => _Targets(memberId: memberId, day: day),
);

class _Targets extends ConsumerWidget {
  const _Targets({required this.memberId, required this.day});

  final String memberId;
  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final k = context.k;
    ref.watch(gymProvider.select((g) => g.meals));
    final gym = ref.read(gymProvider);
    final diet = gym.dietOf(memberId);
    final eaten = gym.eatenOn(memberId, day);
    final goal = diet.target;
    final author = gym.personOrNull(diet.authorId);
    (String, double, double, String) grams(String name, double a, double b) =>
        (name, a, b, '${a.round()} of ${b.round()} g');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MeterList(
          rows: [
            (
              'Energy',
              eaten.kcal,
              goal.kcal,
              '${Fmt.number(eaten.kcal.round())} of '
                  '${Fmt.number(goal.kcal.round())} kcal',
            ),
            grams('Protein', eaten.protein, goal.protein),
            grams('Carbs', eaten.carbs, goal.carbs),
            grams('Fat', eaten.fat, goal.fat),
          ],
        ),
        const V(Gap.xl),
        if (diet.note.isNotEmpty) ...[
          Text(diet.note, style: KType.body.tint(k.ink)),
          const V(4),
        ],
        Text(
          author == null
              ? 'Worked out from your weight, your goal and how often you train.'
              : 'Set by ${author.firstName} on ${Fmt.date(diet.updated)}.',
          style: KType.caption.tint(k.muted),
        ),
        if (author != null) ...[
          const V(Gap.lg),
          KButton(
            'Ask ${author.firstName} to change them',
            kind: KButtonKind.tonal,
            size: KButtonSize.medium,
            onPressed: () {
              Navigator.pop(context);
              context.push('/chat/${author.id}');
            },
          ),
        ],
      ],
    );
  }
}

/// Changes the amount of something that was eaten, or takes it off.
Future<void> editMeal(BuildContext context, WidgetRef ref, MealEntry entry) {
  final food = foodById(entry.foodId);
  var qty = entry.qty;
  void save(BuildContext sheet, double to) {
    Navigator.pop(sheet);
    if (to == entry.qty) return;
    attempt(
      context,
      () => changeAmount(ref.read(gymProvider.notifier), entry, to),
      done: to == 0
          ? 'Removed ${food.name}'
          : 'Changed to ${amountText(food, to)}',
    );
  }

  return showKSheet<void>(
    context,
    title: food.name,
    subtitle: '${food.serving} each',
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final k = context.k;
        final sum = food.macros * qty;
        return Column(
          children: [
            KStepper(
              label: 'servings',
              value: qty,
              min: .5,
              max: 20,
              step: .5,
              onChanged: (v) => setState(() => qty = v),
            ),
            const V(Gap.md),
            Text(
              '${Fmt.number(sum.kcal.round())} kcal, '
              '${sum.protein.round()} g protein',
              style: KType.body.tint(k.muted),
            ),
            const V(Gap.xl),
            KButton('Save', expand: true, onPressed: () => save(context, qty)),
            const V(Gap.sm),
            KButton(
              'Remove',
              kind: KButtonKind.tonal,
              expand: true,
              onPressed: () => save(context, 0),
            ),
          ],
        );
      },
    ),
  );
}
