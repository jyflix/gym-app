import 'package:flutter/widgets.dart';

import '../../../core/core.dart';
import '../../../data/data.dart';

/// Kinds of food to choose from.
enum FoodKind {
  all('All', Ph.forkKnifeFill),
  vegan('Vegan', Ph.leafFill),
  vegetarian('Vegetarian', Ph.carrotFill),
  egg('Egg', Ph.eggFill),
  meat('Meat', Ph.cookingPotFill),
  fish('Fish', Ph.fishFill),
  drinks('Drinks', Ph.pintGlassFill);

  const FoodKind(this.label, this.icon);

  final String label;
  final IconData icon;

  bool has(Food f) => switch (this) {
    all => true,
    vegan => f.isVegan,
    vegetarian => f.isVegetarian,
    egg => f.tags.contains(FoodTag.egg),
    meat => f.tags.contains(FoodTag.meat),
    fish => f.tags.contains(FoodTag.fish),
    drinks => f.tags.contains(FoodTag.drink),
  };

  /// What a food is, for its own page: the strictest diet it fits.
  static FoodKind of(Food f) => f.isVegan
      ? vegan
      : f.isVegetarian
      ? vegetarian
      : values.firstWhere((k) => k.index > 2 && k.has(f), orElse: () => all);
}

/// Grams of protein in 100 kcal: how hard a food works for its energy.
double proteinPer100(Food f) =>
    f.macros.kcal <= 0 ? 0 : f.macros.protein / f.macros.kcal * 100;

/// Whether someone who eats [e] would eat this.
bool suits(Food f, Eating e) => switch (e) {
  Eating.everything => true,
  Eating.eggs => f.isVegetarian || f.tags.contains(FoodTag.egg),
  Eating.vegetarian => f.isVegetarian,
  Eating.vegan => f.isVegan,
};

/// The picture on a food's plate.
IconData foodPicture(Food f) => switch (f.id) {
  'idli' ||
  'dal' ||
  'rajma' ||
  'chole' ||
  'khichdi' ||
  'soup' => Ph.bowlSteamFill,
  'dosa' || 'masala_dosa' || 'paratha' => Ph.pizzaFill,
  'oats' || 'muesli' => Ph.grainsFill,
  'pb_toast' || 'roti' || 'veg_sandwich' => Ph.breadFill,
  'avocado_toast' => Ph.avocadoFill,
  'omelette' || 'egg_whites' || 'egg_bhurji' => Ph.eggCrackFill,
  'palak_paneer' || 'paneer_tikka' || 'paneer_bhurji' => Ph.cheeseFill,
  'veg_sabzi' => Ph.carrotFill,
  'salad' => Ph.leafFill,
  'sprouts' => Ph.plantFill,
  'tofu_stir_fry' || 'soya_chunks' || 'veg_biryani' => Ph.cookingPotFill,
  'chicken_wrap' => Ph.hamburgerFill,
  'prawns' => Ph.shrimpFill,
  'banana' || 'apple' || 'mango' => Ph.orangeFill,
  'papaya' => Ph.orangeSliceFill,
  'dates' => Ph.cherriesFill,
  'almonds' || 'chana' => Ph.acornFill,
  'makhana' => Ph.popcornFill,
  'protein_bar' || 'dark_chocolate' => Ph.cookieFill,
  'chai' || 'filter_coffee' || 'black_coffee' => Ph.coffeeFill,
  _ => switch (FoodKind.of(f)) {
    _ when FoodKind.drinks.has(f) => Ph.pintGlassFill,
    FoodKind.all || FoodKind.vegan || FoodKind.vegetarian => Ph.bowlFoodFill,
    final kind => kind.icon,
  },
};
