import 'package:flutter/foundation.dart';

import '../../../data/data.dart';
import 'split.dart';

/// A meal plan that is being written. Nothing reaches the client until it is
/// saved.
@immutable
class PlanDraft {
  const PlanDraft({
    required this.kcal,
    required this.split,
    required this.waterMl,
    required this.meals,
    required this.note,
  });

  factory PlanDraft.of(DietPlan plan) => PlanDraft(
    kcal: plan.target.kcal.clamp(leastKcal, mostKcal),
    split: Split.of(plan.target),
    waterMl: plan.waterMl,
    meals: {for (final m in plan.meals) m.slot: m},
    note: plan.note,
  );

  static const leastKcal = 1000.0;
  static const mostKcal = 5000.0;

  final double kcal;
  final Split split;
  final int waterMl;
  final Map<MealSlot, PlannedMeal> meals;
  final String note;

  Macros get target => split.gramsFor(kcal);

  PlanDraft copyWith({
    double? kcal,
    Split? split,
    int? waterMl,
    Map<MealSlot, PlannedMeal>? meals,
    String? note,
  }) => PlanDraft(
    kcal: kcal ?? this.kcal,
    split: split ?? this.split,
    waterMl: waterMl ?? this.waterMl,
    meals: meals ?? this.meals,
    note: note ?? this.note,
  );

  /// Sets what is said about one meal, or takes it out when both are empty.
  PlanDraft withMeal(MealSlot slot, String title, String detail) {
    final next = {...meals};
    if (title.trim().isEmpty && detail.trim().isEmpty) {
      next.remove(slot);
    } else {
      next[slot] = PlannedMeal(
        slot: slot,
        title: title.trim().isEmpty ? slot.label : title.trim(),
        detail: detail.trim(),
      );
    }
    return copyWith(meals: next);
  }

  /// The finished plan. The store adds who wrote it and when.
  DietPlan planFor(String memberId, {required DateTime at}) => DietPlan(
    memberId: memberId,
    target: target,
    waterMl: waterMl,
    meals: [for (final slot in MealSlot.values) ?meals[slot]],
    note: note.trim(),
    updated: at,
  );

  /// Whether a client would notice the difference. Turning the plate without
  /// changing its parts is none.
  bool sameAs(PlanDraft other) {
    final a = target;
    final b = other.target;
    String words(PlanDraft d) => [
      for (final s in MealSlot.values)
        '${d.meals[s]?.title}|${d.meals[s]?.detail}',
      d.note.trim(),
    ].join('\n');
    return a.kcal == b.kcal &&
        a.protein == b.protein &&
        a.carbs == b.carbs &&
        a.fat == b.fat &&
        waterMl == other.waterMl &&
        words(this) == words(other);
  }
}
