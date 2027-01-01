import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/core.dart';
import '../../data/data.dart';

/// The picture that stands for a food in lists, and that drops on the plate.
IconData foodIcon(Food food) =>
    _icons[food.id] ??
    switch (food) {
      _ when food.tags.contains(FoodTag.drink) => Ph.pintGlassFill,
      _ when food.tags.contains(FoodTag.fish) => Ph.fishFill,
      _ when food.tags.contains(FoodTag.egg) => Ph.eggFill,
      _ when food.tags.contains(FoodTag.meat) => Ph.cookingPotFill,
      _ => Ph.bowlFoodFill,
    };

const _icons = {
  'idli': Ph.bowlSteamFill,
  'dosa': Ph.pizzaFill,
  'masala_dosa': Ph.pizzaFill,
  'poha': Ph.bowlFoodFill,
  'upma': Ph.bowlFoodFill,
  'paratha': Ph.pizzaFill,
  'oats': Ph.grainsFill,
  'muesli': Ph.grainsFill,
  'pb_toast': Ph.breadFill,
  'avocado_toast': Ph.avocadoFill,
  'boiled_eggs': Ph.eggFill,
  'omelette': Ph.eggCrackFill,
  'egg_whites': Ph.eggCrackFill,
  'egg_bhurji': Ph.eggCrackFill,
  'roti': Ph.breadFill,
  'rice': Ph.bowlFoodFill,
  'brown_rice': Ph.bowlFoodFill,
  'dal': Ph.bowlSteamFill,
  'rajma': Ph.bowlSteamFill,
  'chole': Ph.bowlSteamFill,
  'khichdi': Ph.bowlSteamFill,
  'palak_paneer': Ph.cheeseFill,
  'paneer_tikka': Ph.cheeseFill,
  'paneer_bhurji': Ph.cheeseFill,
  'veg_sabzi': Ph.carrotFill,
  'salad': Ph.leafFill,
  'sprouts': Ph.plantFill,
  'tofu_stir_fry': Ph.cookingPotFill,
  'soya_chunks': Ph.cookingPotFill,
  'veg_biryani': Ph.cookingPotFill,
  'chicken_wrap': Ph.hamburgerFill,
  'prawns': Ph.shrimpFill,
  'veg_sandwich': Ph.breadFill,
  'soup': Ph.bowlSteamFill,
  'banana': Ph.orangeFill,
  'apple': Ph.orangeFill,
  'mango': Ph.orangeFill,
  'papaya': Ph.orangeSliceFill,
  'dates': Ph.cherriesFill,
  'almonds': Ph.acornFill,
  'chana': Ph.acornFill,
  'makhana': Ph.popcornFill,
  'protein_bar': Ph.cookieFill,
  'chai': Ph.coffeeFill,
  'filter_coffee': Ph.coffeeFill,
  'black_coffee': Ph.coffeeFill,
  'dark_chocolate': Ph.cookieFill,
};

/// How much was eaten: "1 bowl", "1.5 × 1 cup".
String amountText(Food food, double qty) =>
    qty == 1 ? food.serving : '${Fmt.plain(qty)} × ${food.serving}';

/// Meals of the day in words and on the clock.
extension MealWords on MealSlot {
  /// For the middle of a sentence.
  String get word => label.toLowerCase();

  String get isNext => switch (this) {
    MealSlot.snack => 'A snack is next',
    _ => '$label is next',
  };

  String get addText => switch (this) {
    MealSlot.snack => 'Add a snack',
    _ => 'Add $word',
  };

  /// When this meal usually happens, for entries on an earlier day.
  DateTime usualTime(DateTime day) {
    final (h, m) = switch (this) {
      MealSlot.breakfast => (8, 15),
      MealSlot.lunch => (13, 15),
      MealSlot.snack => (16, 45),
      MealSlot.dinner => (20, 30),
    };
    return DateTime(day.year, day.month, day.day, h, m);
  }
}

/// The meal people eat around [t].
MealSlot slotAt(DateTime t) => switch (t.hour) {
  < 11 => MealSlot.breakfast,
  < 15 => MealSlot.lunch,
  < 18 => MealSlot.snack,
  _ => MealSlot.dinner,
};

/// Which foods someone eats.
extension EatingRule on Eating {
  bool allows(Food f) => switch (this) {
    Eating.everything => true,
    Eating.eggs => f.isVegetarian || f.tags.contains(FoodTag.egg),
    Eating.vegetarian => f.isVegetarian,
    Eating.vegan => f.isVegan,
  };

  /// Name of the switch that hides the rest.
  String get onlyText => switch (this) {
    Eating.everything => 'Everything',
    Eating.eggs => 'Only vegetarian food and eggs',
    Eating.vegetarian => 'Only vegetarian food',
    Eating.vegan => 'Only vegan food',
  };
}

/// Rebuilds when the meal plan changes, or what it is worked out from when there
/// is none, and returns it.
DietPlan watchDiet(WidgetRef ref, String memberId) {
  ref
    ..watch(gymProvider.select((g) => g.diets[memberId]))
    ..watch(gymProvider.select((g) => g.weightOf(memberId)))
    ..watch(gymProvider.select((g) => g.profiles[memberId]));
  return ref.read(gymProvider).dietOf(memberId);
}

/// Questions about food that only these screens ask.
extension FuelQueries on GymState {
  /// The next meal without an entry, from the time of day on. Null when the
  /// rest of today is logged.
  MealSlot? nextMeal(String memberId, DateTime t) {
    final done = {for (final m in mealsOn(memberId, t)) m.slot};
    for (final slot in MealSlot.values.skip(slotAt(t).index)) {
      if (!done.contains(slot)) return slot;
    }
    return null;
  }

  /// Foods this member logs most, those of [slot] first.
  List<Food> usualFoods(String memberId, MealSlot slot, {int most = 6}) {
    final score = <String, double>{};
    for (final (i, m) in meals.where((m) => m.memberId == memberId).indexed) {
      // Recent ones win a tie.
      final points = (m.slot == slot ? 10 : 1) - i * .001;
      score.update(m.foodId, (v) => v + points, ifAbsent: () => points);
    }
    final ids = score.keys.toList()
      ..sort((a, b) => score[b]!.compareTo(score[a]!));
    final eats = profileOf(memberId).eating;
    return [
      for (final id in ids)
        if (foodById(id) case final f when f.id == id && eats.allows(f)) f,
    ].take(most).toList();
  }

  /// One sentence on what today still needs and two foods that bring it, from
  /// what this member eats. Null when the day is about full.
  String? gapIdea(String memberId, Macros eaten, Macros target) {
    double open(double a, double b) => b <= 0 ? 0 : (b - a) / b;
    final gaps = [
      // Protein is the hard one, so it goes first when it is close.
      ('protein', open(eaten.protein, target.protein) + .1),
      ('carbs', open(eaten.carbs, target.carbs)),
      ('fat', open(eaten.fat, target.fat)),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final (name, gap) = gaps.first;
    if (gap < .2) return null;
    double rich(Food f) => f.macros.kcal <= 0
        ? 0
        : switch (name) {
                'protein' => f.macros.protein * 4,
                'carbs' => f.macros.carbs * 4,
                _ => f.macros.fat * 9,
              } /
              f.macros.kcal;
    final times = <String, int>{};
    for (final m in meals) {
      if (m.memberId == memberId) {
        times.update(m.foodId, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final eats = profileOf(memberId).eating;
    final ideas =
        [
          for (final f in foodLibrary)
            if (eats.allows(f) &&
                !f.tags.contains(FoodTag.drink) &&
                f.macros.kcal >= 90 &&
                rich(f) >= .4)
              f,
        ]..sort((a, b) {
          final known = (times[b.id] ?? 0).compareTo(times[a.id] ?? 0);
          return known != 0 ? known : rich(b).compareTo(rich(a));
        });
    if (ideas.length < 2) return null;
    return 'Mostly $name to go. ${ideas[0].name} or '
        '${_lower(ideas[1].name)} would do it.';
  }
}

String _lower(String s) =>
    s.isEmpty ? s : '${s[0].toLowerCase()}${s.substring(1)}';
