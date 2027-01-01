import 'package:material_ui/material_ui.dart';

import '../../../core/core.dart';
import '../../../domain/nutrition.dart';

/// What energy is made of, in the order it lies on a plate: clockwise from the
/// top.
enum Macro {
  protein('Protein', 4),
  carbs('Carbs', 4),
  fat('Fat', 9);

  const Macro(this.label, this.kcalPerGram);

  final String label;
  final int kcalPerGram;

  /// For the middle of a sentence.
  String get word => label.toLowerCase();

  double of(Macros m) => switch (this) {
    protein => m.protein,
    carbs => m.carbs,
    fat => m.fat,
  };

  double kcalOf(Macros m) => of(m) * kcalPerGram;

  /// Its glaze: one hue, strongest for protein, since that is what people are
  /// short of. The same on every plate and next to it.
  Color glaze(KPalette k) => switch (this) {
    protein => k.accent,
    carbs => Color.lerp(k.accent, Plate.white.fill, .46)!,
    fat => Color.lerp(k.accent, Plate.white.fill, .7)!,
  };

  /// Letters on the glaze.
  Color onGlaze(KPalette k) =>
      this == protein ? k.onAccent : Plate.white.onFill;
}

/// Share of the energy each part brings: protein, carbs, fat. Adds up to 1, or
/// is all zero for water and black coffee.
List<double> energySplit(Macros m) {
  final kcal = [for (final part in Macro.values) part.kcalOf(m)];
  final sum = kcal.fold(0.0, (a, b) => a + b);
  return [for (final v in kcal) sum <= 0 ? 0 : v / sum];
}
