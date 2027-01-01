import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../domain/nutrition.dart';
import '../plate/macro.dart';

/// How a day's energy is shared out, as three borders on the rim of a plate.
///
/// It always adds up: what one part gains, its neighbours give. Nobody can be
/// pushed below what a body needs.
@immutable
class Split {
  const Split(this.shares, {this.start = 0});

  /// The split of [target], stretched to fill the plate. Written plans are
  /// rounded, so their grams rarely add up to the last kilocalorie: protein and
  /// fat stay as they are, and carbs take the rest.
  factory Split.of(Macros target) {
    final kcal = target.kcal;
    if (kcal <= 0) return const Split([.25, .47, .28]);
    final protein = (target.protein * 4 / kcal).clamp(
      least[0],
      1 - least[1] - least[2],
    );
    final fat = (target.fat * 9 / kcal).clamp(least[2], 1 - least[1] - protein);
    return Split([protein, 1 - protein - fat, fat]);
  }

  /// Protein, carbs and fat as parts of 1.
  final List<double> shares;

  /// Where protein begins, in turns from the top. Moves when its first border
  /// is dragged.
  final double start;

  /// The smallest share each part can have: protein, carbs, fat.
  static const least = [.1, .1, .15];

  double of(Macro m) => shares[m.index];

  /// Whole percent that always add up to 100.
  int percentOf(Macro m) {
    final protein = (shares[0] * 100).round();
    final fat = (shares[2] * 100).round();
    return switch (m) {
      Macro.protein => protein,
      Macro.carbs => 100 - protein - fat,
      Macro.fat => fat,
    };
  }

  /// Whether [m] can't give anything more.
  bool isLeast(Macro m) => of(m) <= least[m.index] + .0005;

  /// The fewest and the most grams of [m] in a day of [kcal].
  (double, double) rangeOf(Macro m, double kcal) {
    final others = 1 - least.fold(0.0, (a, b) => a + b) + least[m.index];
    final per = kcal / m.kcalPerGram;
    return (
      (least[m.index] * per).ceilToDouble(),
      (others * per).floorToDouble(),
    );
  }

  /// Where each part ends, in turns from the top.
  List<double> get ends => [
    start + shares[0],
    start + shares[0] + shares[1],
    start + 1,
  ];

  /// Moves the border after part [i] by [by] turns, clockwise when positive. The
  /// part in front of it gives first. When that has nothing left, it pushes the
  /// next border along.
  Split push(int i, double by) {
    final next = (i + 1) % 3;
    final other = (i + 2) % 3;
    final (grows, gives) = by > 0 ? (i, next) : (next, i);
    final s = [...shares];
    double take(int from, double want) {
      final got = math.min(want, math.max(0.0, s[from] - least[from]));
      s[from] -= got;
      s[grows] += got;
      return got;
    }

    final first = take(gives, by.abs());
    final second = take(other, by.abs() - first);
    // Protein starts at the last border. It moves when that one is dragged, or
    // pushed along by its neighbour.
    final pushed = by > 0 ? next : other;
    final moved = (i == 2 ? first + second : 0) + (pushed == 2 ? second : 0);
    return Split(s, start: start + (by > 0 ? moved : -moved));
  }

  /// Gives [macro] another share. Carbs make up for protein and fat, and fat
  /// makes up for carbs.
  Split withShare(Macro macro, double share) {
    final s = [...shares];
    final m = macro.index;
    final donors = switch (macro) {
      Macro.protein => const [1, 2],
      Macro.carbs => const [2, 0],
      Macro.fat => const [1, 0],
    };
    var by = share - s[m];
    if (by < 0) {
      by = math.max(by, math.min(0, least[m] - s[m]));
      s[m] += by;
      s[donors.first] -= by;
      return Split(s, start: start);
    }
    for (final d in donors) {
      final got = math.min(by, math.max(0.0, s[d] - least[d]));
      s[d] -= got;
      s[m] += got;
      by -= got;
    }
    return Split(s, start: start);
  }

  /// The grams for a day of [kcal]. Whole numbers that add up, give or take a
  /// bite.
  Macros gramsFor(double kcal) {
    final protein = (shares[0] * kcal / 4).roundToDouble();
    final fat = (shares[2] * kcal / 9).roundToDouble();
    return Macros(
      kcal: kcal,
      protein: protein,
      carbs: math.max(0, ((kcal - protein * 4 - fat * 9) / 4).roundToDouble()),
      fat: fat,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Split &&
      other.start == start &&
      listEquals(other.shares, shares);

  @override
  int get hashCode => Object.hash(start, Object.hashAll(shares));
}
