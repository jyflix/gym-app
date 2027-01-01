import 'dart:math' as math;

import '../../../core/core.dart';
import '../../../data/data.dart';
import 'draft.dart';
import 'split.dart';

/// Places to start a plan from.
enum Starter {
  current('Current plan'),
  worked('Worked out'),
  leaner('Fat loss'),
  muscle('Muscle'),
  balanced('Balanced'),
  plants('Vegetarian protein');

  const Starter(this.label);

  final String label;

  /// What the chip says for someone who eats [e].
  String labelFor(Eating e) =>
      this == plants && e == Eating.vegan ? 'Vegan protein' : label;
}

/// What a client burns on a usual day, in kcal: Mifflin-St Jeor with their
/// weekly training, averaged over sexes. The same sum the app uses for its own
/// suggestion, before the goal is added.
double upkeepOf(GymState g, String memberId) {
  final p = g.profileOf(memberId);
  final kg = g.weightOf(memberId) ?? p.targetKg;
  final age = now().year - p.birthYear;
  final rest = 10 * kg + 6.25 * p.heightCm - 5 * age - 78;
  return rest * (1.3 + p.weeklyGoal * .06);
}

/// What a plan of [kcal] does to body weight, in kilos a week.
double weeklyChange(double kcal, double upkeep) => (kcal - upkeep) * 7 / 7700;

/// The same in words, and whether it is a good idea.
({String text, bool wise}) effectOf(
  double kcal, {
  required double upkeep,
  required double kg,
}) {
  final week = weeklyChange(kcal, upkeep);
  if (kcal < 1200) {
    return (text: 'Too little to get enough of everything', wise: false);
  }
  final by = Fmt.kg(math.max(.1, (week.abs() * 10).round() / 10));
  if (week.abs() < .05) {
    return (text: 'Keeps the weight where it is', wise: true);
  }
  if (week < 0) {
    return week < -kg * .01
        ? (text: 'Takes off $by a week, too fast', wise: false)
        : (text: 'Takes off about $by a week', wise: true);
  }
  return week > kg * .0075
      ? (text: 'Puts on $by a week, mostly fat', wise: false)
      : (text: 'Puts on about $by a week', wise: true);
}

/// A draft to start from, tailored to one client. [now] is the draft as it is:
/// what a starter has nothing to say about stays.
PlanDraft startFrom(
  Starter starter,
  GymState g,
  String memberId, {
  required PlanDraft saved,
  required PlanDraft now,
}) {
  final p = g.profileOf(memberId);
  final kg = g.weightOf(memberId) ?? p.targetKg;
  final upkeep = upkeepOf(g, memberId);
  final water = ((kg * 35) / 250).round() * 250;

  PlanDraft make({
    required double shift,
    required double protein,
    required double fat,
    required double mostProtein,
    required String note,
  }) {
    final kcal = (((upkeep + shift) / 10).round() * 10.0).clamp(
      1300.0,
      PlanDraft.mostKcal,
    );
    final share = (protein * kg * 4 / kcal).clamp(.15, mostProtein);
    return PlanDraft(
      kcal: kcal,
      split: Split([share, 1 - share - fat, fat]),
      waterMl: water,
      meals: _ideas(starter, p.eating),
      note: note,
    );
  }

  return switch (starter) {
    Starter.current => saved,
    Starter.worked => () {
      final plan = g.suggestDiet(memberId);
      return now.copyWith(
        kcal: plan.target.kcal.clamp(PlanDraft.leastKcal, PlanDraft.mostKcal),
        split: Split.of(plan.target),
        waterMl: plan.waterMl,
      );
    }(),
    Starter.leaner => make(
      shift: -400,
      protein: 2,
      fat: .27,
      mostProtein: .35,
      note: 'Protein and vegetables first. Rice stays, just less of it.',
    ),
    Starter.muscle => make(
      shift: 300,
      protein: 1.8,
      fat: .25,
      mostProtein: .3,
      note:
          'Eat before you are hungry. Something with protein every four hours.',
    ),
    Starter.balanced => make(
      shift: 0,
      protein: 1.4,
      fat: .3,
      mostProtein: .22,
      note: 'Nothing is off limits. Aim for this on most days, not on all.',
    ),
    Starter.plants => make(
      shift: 0,
      protein: 1.6,
      fat: .28,
      mostProtein: .27,
      note:
          'Mix a pulse with a grain at every meal. Together they have it all.',
    ),
  };
}

/// What the starters suggest for one meal, for someone who eats [e].
List<PlannedMeal> ideasFor(MealSlot slot, Eating e) => [
  for (final s in const [
    Starter.balanced,
    Starter.leaner,
    Starter.muscle,
    Starter.plants,
  ])
    ?_ideas(s, e)[slot],
];

/// Something with protein that fits how a client eats, for the middle of a
/// sentence.
String _palm(Eating e) => switch (e) {
  Eating.everything => 'chicken or fish',
  Eating.eggs => 'eggs or paneer',
  Eating.vegetarian => 'paneer or dal',
  Eating.vegan => 'tofu or soya',
};

Map<MealSlot, PlannedMeal> _ideas(Starter s, Eating e) {
  final vegan = e == Eating.vegan;
  final eggs = e == Eating.everything || e == Eating.eggs;
  final palm = _palm(e);
  final (breakfast, lunch, snack, dinner) = switch (s) {
    Starter.leaner => (
      (
        'Protein first',
        eggs
            ? 'Three eggs and a fruit.'
            : vegan
            ? 'Sprouts chaat and a fruit.'
            : 'Greek yoghurt with a fruit and a few almonds.',
      ),
      (
        'Half a plate of greens',
        'A palm of $palm, one roti, the rest sabzi and salad.',
      ),
      (
        'Only when hungry',
        vegan
            ? 'Roasted chana or an apple.'
            : 'Roasted chana or a glass of chaas.',
      ),
      ('Light and early', 'Lentil soup with $palm. Done two hours before bed.'),
    ),
    Starter.muscle => (
      (
        'A big start',
        'Oats with a scoop of ${vegan ? 'pea protein' : 'whey'}, a banana and peanut butter.',
      ),
      ('Rice, curry, protein', 'Two fists of rice and a big helping of $palm.'),
      ('Around training', 'A shake and a banana within an hour.'),
      ('Take seconds', 'Rotis, $palm and sabzi. Go back for more.'),
    ),
    Starter.plants => (
      (
        'Sprouts or idli',
        vegan
            ? 'With sambar and a glass of soy milk.'
            : 'With sambar and a bowl of curd.',
      ),
      ('Rajma or chole with rice', 'A full bowl, and a salad next to it.'),
      ('Roasted chana', 'A handful. Add a few almonds on training days.'),
      (
        vegan ? 'Tofu and greens' : 'Paneer and greens',
        vegan
            ? 'A tofu stir fry with brown rice.'
            : 'Palak paneer with two rotis.',
      ),
    ),
    _ => (
      (
        'Something slow',
        'Oats, poha or idli, with ${eggs
            ? 'an egg'
            : vegan
            ? 'sprouts'
            : 'curd'} next to it.',
      ),
      ('Dal, sabzi, roti', 'A bowl of each. Rice instead of roti is fine.'),
      ('Fruit and nuts', 'One fruit and a small handful of almonds.'),
      ('Like lunch, but smaller', 'With $palm on most evenings.'),
    ),
  };
  PlannedMeal meal(MealSlot slot, (String, String) words) =>
      PlannedMeal(slot: slot, title: words.$1, detail: words.$2);
  return {
    MealSlot.breakfast: meal(MealSlot.breakfast, breakfast),
    MealSlot.lunch: meal(MealSlot.lunch, lunch),
    MealSlot.snack: meal(MealSlot.snack, snack),
    MealSlot.dinner: meal(MealSlot.dinner, dinner),
  };
}
